# frozen_string_literal: true

module Jobs
  class AutoPurgeDeletedPosts < ::Jobs::Scheduled
    every 1.day

    def execute(_args)
      return unless SiteSetting.auto_purge_deleted_posts_enabled

      unless SiteSetting.can_permanently_delete
        Rails.logger.warn(
          "[auto-purge-deleted-posts] Skipped: core site setting `can_permanently_delete` is disabled."
        )
        return
      end

      retention_days = SiteSetting.auto_purge_deleted_posts_retention_days.to_i
      batch_size = SiteSetting.auto_purge_deleted_posts_batch_size.to_i
      cutoff = retention_days.days.ago

      scope = candidate_scope(cutoff)

      # Match Discourse core's bulk-destroy behavior: process topic first posts
      # before replies, because permanently deleting a first post also permanently
      # deletes every remaining post in that topic.
      first_post_ids =
        scope
          .where(post_number: 1)
          .order(deleted_at: :asc, id: :asc)
          .limit(batch_size)
          .pluck(:id)

      remaining = batch_size - first_post_ids.length

      reply_ids =
        if remaining.positive?
          scope
            .where.not(post_number: 1)
            .order(deleted_at: :asc, id: :asc)
            .limit(remaining)
            .pluck(:id)
        else
          []
        end

      candidate_ids = first_post_ids + reply_ids

      if SiteSetting.auto_purge_deleted_posts_dry_run
        Rails.logger.warn(
          "[auto-purge-deleted-posts] DRY RUN: #{candidate_ids.length} post(s) would be permanently deleted; " \
          "cutoff=#{cutoff.iso8601}, ids=#{candidate_ids.join(",")}"
        )
        return
      end

      deleted_count = 0

      candidate_ids.each do |post_id|
        post = Post.with_deleted.find_by(id: post_id)
        next unless post
        next if post.deleted_at.blank? || post.deleted_at >= cutoff

        topic = Topic.with_deleted.find_by(id: post.topic_id)
        next unless topic
        next if protected_topic?(topic)

        PostDestroyer
          .new(
            Discourse.system_user,
            post,
            context: I18n.t("auto_purge_deleted_posts.context", days: retention_days),
            force_destroy: true,
          )
          .destroy

        deleted_count += 1
      rescue => e
        Discourse.handle_job_exception(
          e,
          message: "Auto-purging old deleted post",
          extra: { post_id: post_id },
        )
      end

      Rails.logger.info(
        "[auto-purge-deleted-posts] Permanently deleted #{deleted_count} candidate post(s); cutoff=#{cutoff.iso8601}"
      )
    end

    private

    def candidate_scope(cutoff)
      scope =
        Post
          .with_deleted
          .where.not(deleted_at: nil)
          .where("posts.deleted_at < ?", cutoff)
          .joins("INNER JOIN topics ON topics.id = posts.topic_id")

      unless SiteSetting.auto_purge_deleted_posts_include_private_messages
        scope = scope.where("topics.archetype <> ?", Archetype.private_message)
      end

      # Never auto-purge Discourse's special policy/category definition topics.
      scope
        .where.not(topic_id: [SiteSetting.tos_topic_id, SiteSetting.privacy_topic_id].compact)
        .where(
          "NOT EXISTS (
            SELECT 1
            FROM categories c
            WHERE c.topic_id = posts.topic_id
          )",
        )
    end

    def protected_topic?(topic)
      return true if topic.id == SiteSetting.tos_topic_id
      return true if topic.id == SiteSetting.privacy_topic_id
      return true if Category.exists?(topic_id: topic.id)
      return true if !SiteSetting.auto_purge_deleted_posts_include_private_messages && topic.private_message?

      false
    end
  end
end
