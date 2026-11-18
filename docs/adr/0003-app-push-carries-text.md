# App Pushes carry up to ~200 characters of content

Pushover pushes deliberately carried only Project and Session names. App Pushes also carry up to ~200 characters of the entry's content (the system alert's detail, such as the free disk space or the API error), so the Main Operator can judge from the Lock Screen how urgent it is; that text passes through Apple's push service. We rejected an empty push enriched by a Notification Service Extension fetching from cc.grekko.de: that fetch must pass Cloudflare Access from an extension and would fail often, for more work.

2026-11-18: examples updated to system alerts (App Pushes are system alerts only since 2026-11-13, Command Center ADR 0019); the decision is unchanged. Approved by the Main Operator.
