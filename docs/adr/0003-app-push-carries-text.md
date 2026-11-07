# App Pushes carry up to ~200 characters of content

Pushover pushes deliberately carried only Project and Session names. App Pushes also carry up to ~200 characters of the entry's content (the question, Handback summary or Proposal title), so the Main Operator can decide from the Lock Screen; that text passes through Apple's push service. We rejected an empty push enriched by a Notification Service Extension fetching from cc.grekko.de: that fetch must pass Cloudflare Access from an extension and would fail often, for more work.
