# frozen_string_literal: true

# name: discourse-auto-purge-deleted-posts
# about: Permanently purges old soft-deleted Discourse posts after a configurable retention period.
# version: 0.2.0
# authors: Townhouse
# url: https://example.invalid/discourse-auto-purge-deleted-posts
# required_version: 2026.7.0

enabled_site_setting :auto_purge_deleted_posts_enabled

after_initialize do
  require_relative "app/jobs/scheduled/auto_purge_deleted_posts"
end
