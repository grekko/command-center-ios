# The Needs-you Card runs on one device, picked in Dashboard Settings

Status: accepted 2026-11-18 by the Main Operator (Brief of 2026-11-18: "my iPhone shows two Live Activity cards"; "Live Activities should be a opt-in setting, which I'll turn on only on the iPhone").

CC was installed on the iPad on 2026-11-13. From then on the Command Center sent each push-to-start to both devices' tokens but kept one Card row: whichever device reported its Card last. When the iPad reported last, the iPhone's Card got no more updates. Its 8 h restart also came after iOS had ended the old Card (`410 ExpiredToken` on the end push), which then stayed on the Lock Screen up to 4 h next to the new one. The result was two Cards on the iPhone, one of them frozen.

Decided:

- **One Card Device, opt-in.** The Card runs only on the device where the Main Operator turned on "Needs-you Card on this device" in the Command Center's Dashboard Settings, next to the Theme. Off everywhere until picked. While one device has it on, turning it on is greyed out on every other device and browser ("On for iPhone"); to move the Card, turn it off first, from any device or browser. Turning it off ends the Card. A device whose APNs token is reported gone stops being the Card Device.
- **The Command Center holds the setting and the Card**, as it already holds the devices: no app setting, no app-side ending of Cards. The app only tells it which device it is: `model` (iPhone or iPad) in `POST /native/devices`, and the cookie `cc_device` with its APNs token, which the settings page and every `/native/*` request then carry (spec NC-21, NC-22).
- **The restart comes before iOS's 8 h limit** (Command Center side), so its end push still lands and the old Card disappears at once.

Amended 2026-11-18: any device may turn it off; approved by the Main Operator. Turning it on stays limited to the viewing device while no device or that one is the Card Device. Reason: a reinstalled or restored iPhone gets a new `devices` row while the old row stays the Card Device until APNs reports its token gone, and with the switch greyed out nothing could turn it off.

Rejected: keeping a Card in sync on every device. It needs one Card per device on the server (start, update, end, restart, NC-17 and the Approve's update each per device), the device's identity on every Card token from a background launch, and a contract change in both repos, for a second screen the Main Operator doesn't want the Card on.

Accepted trade-offs:

- Any device or browser can turn the Card off, so a stray tap on the iPad ends it on the iPhone; turning it on again there restores it.
- iOS gives an app no device name, only the model, so the setting says "On for iPhone", not the device's own name.
- Until the Command Center ships its part, the Card behaves as before (every device with a push-to-start token); the Main Operator turned off Live Activities for CC on the iPad in the meantime.
