# SOCiALS: user guide

Version 2.1.3 · macOS 14 or later (Apple silicon or Intel) · DESKTOP MAC TOOLKIT

SOCiALS brings your messaging apps and social networks into one window. Each account opens the service's official page in its own session, so sign-ins and cookies never move from one account to another. The illustrated version of this guide is the PDF [SOCiALS-documentation-FR-EN.pdf](Guide%20utilisateur/SOCiALS-documentation-FR-EN.pdf).

## Installation

1. Download `SOCiALS.zip` from the latest release on GitHub ("Releases" page).
2. Unzip it, then drag `SOCiALS.app` into Applications.
3. On first launch, click a suggested service or "Choose services…".
4. Sign in as you would in Safari. The session stays on this Mac.

SOCiALS lives in the menu bar and can also appear in the Dock (Settings > General). After your first account it offers an eight-step guided tour, which the Help menu can start again.

## Adding and removing accounts

- ⌘N adds a service: messaging, social networks, work tools, video, or any site by its address.
- You can add several accounts of the same service and label them ("Personal", "Work").
- The "Mac apps" category adds an installed application, which SOCiALS launches or brings to the front.
- To remove an account, open its menu in the sidebar or go to Settings > Services.

## The window

The title band holds the sidebar button, back, forward and reload, the service or person on screen, the choice between one page and Side by Side, Do Not Disturb, and "Go to…" (⌘K). The sidebar switches between People and Services.

## People first

The People view is built from your services' notifications. Each person appears once, even when they write to you on several services. When two names look alike, SOCiALS asks "Same person?" and one click merges them.

- "Waiting for you": a click opens the conversation in the right service.
- "Later": the person comes back at the time you choose (in an hour, this evening, tomorrow morning, Monday morning or on a date).
- "Done" moves the person to "Recent". ⌘Z undoes it.

Names, pictures and previews stay on this Mac. A sleeping service sends no notifications.

## No feed

Each network has its own mode (Settings > Balance):

- Timed: messages first, and the feed for 5, 10, 15 or 30 minutes on demand;
- Off: never a feed;
- Unlimited: the site as it is.

A bubble warns you one minute before the end, then a veil covers the page. You can set a daily limit and days without a feed.

## Calm

Get notified right away, or at set times: 9 AM, 1 PM and 6 PM by default, six at most. Between two summaries nothing interrupts you, except your close contacts ("Always notify me"). Each service can have its own rule, and SOCiALS can follow the Mac's Focus. With Apple Intelligence (macOS 26 or later, Apple silicon) summaries are written on the Mac; otherwise they quote the start of the messages.

## Glance

The menu bar icon shows the faces of the people waiting for you. One click, or ⌥⌘Space from any app, opens a panel where you reply on the service's own page. Esc closes it.

## Lock and curtain

- The lock protects an account with Touch ID, Apple Watch or your Mac password. A locked account hides its page, texts and pictures. It locks again after 5 minutes of inactivity (adjustable), when the Mac sleeps and when it locks; ⌥⌘L locks everything.
- The curtain (⌥⌘R) veils every conversation. It can draw itself when a display is connected or mirrored. Screen sharing in a video call is not detected, so draw it yourself.

## Side by Side

⌥⌘C shows two to four services in phone-sized columns. "+" adds a column, and you can drag a header to move it. A person whose service has no column opens in a temporary column; "Keep" makes it stay. Layouts save the columns, their order and their accounts.

## Shortcuts

| Keys | Action |
|---|---|
| ⌘K | Go to… |
| ⌘1 to ⌘9 | Open one of the first nine accounts |
| ⌃⇥, ⌃⇧⇥ | Next, previous account |
| ⌘N | Add a service |
| ⌘R, ⌘[, ⌘] | Reload, back, forward |
| ⌘+, ⌘−, ⌘0 | Zoom |
| ⌥⌘S | Sidebar |
| ⌥⌘C | Side by Side |
| ⌥⌘Space | Glance, everywhere |
| ⌥⌘R | Curtain, everywhere |
| ⌥⌘L | Lock protected accounts |
| ⌥⌘D | Do Not Disturb |
| ⌘Z | Undo "Done" |
| ⌃⌘F | Full screen |
| ⌘, | Settings |

## Frequent questions

- A page stops responding: ⌘R. A sleeping service reloads on click and keeps its session.
- No notifications: check Settings > Alerts, Do Not Disturb and the macOS settings.
- A sign-in fails: choose "Clear data…" in the account's menu, then sign in again.
- Updates: they are automatic, and Settings > General can also check for one.

## Data and licence

People, summaries and feed time stay in `~/Library/Application Support/SOCiALS`. Settings > Privacy > "Clear all data…" signs you out of every account.

SOCiALS is released under the MIT licence, as is and without warranty. It is inspired by Franz, with no connection to its authors. Code: github.com/starbudweiser/SOCiALS. Optional support: github.com/sponsors/starbudweiser.
