# The app logs in through Cloudflare Access in its web view, no service token

cc.grekko.de sits behind Cloudflare Access. The Companion App shows the normal Access login in its web view and keeps the cookie (Access session for the cc.grekko.de application: 30 days); its few native requests (device and Live Activity token registration) reuse that cookie. We rejected an Access service token built into the app: anyone holding the app binary would reach the Command Center, and a Bypass path would put an unauthenticated endpoint in front of a system that starts Workers on the Mac.
