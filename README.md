# discourse-auto-purge-deleted-posts

Target: current Discourse 2026.x (minimum `2026.7.0`).

This plugin permanently deletes old **soft-deleted** posts using Discourse core's
`PostDestroyer` with `force_destroy: true`.

## Safety defaults

- Plugin disabled after install
- 90-day retention
- Dry-run ON
- Private messages excluded
- Maximum 200 candidate posts per daily run
- Requires Discourse core `can_permanently_delete` to be enabled
- Never auto-purges Terms of Service, Privacy Policy, or category-definition topics

## Behavior

- Old deleted reply -> only that reply is permanently deleted.
- Old deleted first post -> Discourse core permanently deletes the entire topic
  and every remaining post in it.
- The scheduled job runs once per day.

## First deployment

1. Rebuild Discourse with the plugin installed.
2. In Admin settings, enable `auto purge deleted posts enabled`.
3. Enable the core `can permanently delete` setting.
4. Keep `auto purge deleted posts dry run` ON.
5. Inspect logs for `[auto-purge-deleted-posts] DRY RUN`.
6. After verifying candidate IDs, turn dry-run OFF.

Permanent deletion cannot be undone.
