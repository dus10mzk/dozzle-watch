# Changelog

## Unreleased
- **My Dozzle log** (private, on this device only): a list of every warning, where you mark each one **Real scam** or **False alarm**, so Dozzle learns what is normal for you. English and Spanish, with read-aloud.
  - Browser add-on: open it from the toolbar button. "False alarm" puts the site on your *Sites I trust* list (no more warnings there). "Real scam" puts it on your *Sites I marked as scams* list (warned right away next time). Keeps only the site name and time. Save a copy or clear it any time.
  - Dozzle Guard: right-click the icon, choose **My Dozzle log**. Marking a remote-control app alarm as a false alarm asks before trusting that app, with a scam warning. "Stop trusting all apps" turns every alarm back on.
  - The monthly report to My Person now includes how many alarms you marked as real scams and false alarms (numbers only).
  - **Phone app**: new **My Dozzle log** page (Home > My Dozzle log). Every red or yellow answer saves the website name or phone number and the time, never the message. "False alarm" is only on the log page, never on a warning, with a "if someone on the phone tells you to press it, hang up" note. The checker uses your marks: a "real scam" site or number turns the answer red right away; a "false alarm" skips the checks on that site or number only, and the message's words are still checked. Read aloud, save a copy, clear, and remove items from the learned lists.
- **Report it** (phone app): a red "Report it" button on every red or yellow answer, on the "Hang up now" screen and in the "I got scammed" guide. It opens a page that sends you to the right official place: FTC (Spanish: ReporteFraude), FBI IC3, IdentityTheft.gov / RobodeIdentidad.gov, Social Security OIG, DoNotCall.gov, Postal Inspection Service, 7726 for texts, reportphishing@apwg.org for emails, and the AARP helpline. Nothing is sent automatically.
- **Works with no internet** (phone app): a stronger offline mode (the app opens and checks messages with no signal, and shows a "No internet right now" bar), a "Put Dozzle on this phone" install button where the phone supports it, home-screen shortcuts (Check, Report, Log), and an optional button that saves picture reading (about 13 MB) for use with no internet.
- **Sleeker look** (phone app): a slim header (sound, language and A+ buttons on one line), softer cards and shadows, calmer letter weights, the home links as a clean list with icons ("More help" and "Practice and get ready"), report places that open one at a time, and a lighter "Read it to me" button. Buttons stay big.
- **Three text sizes** (phone app): Normal, Big and Biggest. The A+ button steps through them, and My Person > Settings shows all three.

## 0.6.1 (prototype)
- Phone app **"Is this a scam?" checker** upgrades (English and Spanish, all on the phone):
  - Check a **phone number** by itself or inside a message: "one-ring" area codes that ring in another country, pay-per-call 900 numbers, fake numbers, risky country codes, and "call this number" tricks. A number alone gets a plain "I can't tell who owns this number" answer, and My Person's own number is recognized.
  - The reasons now show right under the red, yellow or green answer, and Dozzle reads the top two out loud.
  - New patterns: arrest and lawsuit threats, government look-alikes, "move your money to a safe account", Bitcoin machines, fake orders and renewals, family-in-trouble money asks, "Dear customer", and inheritance bait.
  - Big "Paste what I copied" button.

## 0.6.0 (prototype)
- **Dozzle Guard** (Windows tray): alarm when AnyDesk, TeamViewer, UltraViewer, Quick Assist and other remote-control apps start; Ctrl+Alt+D "Get me out" closes browsers stuck on fake virus pages; monthly checkup reminder; monthly report for My Person (numbers only)
- **Browser add-on** (Chrome/Edge): fake virus/support page warning, look-alike site warning, remote-control downloads paused with cancel-and-delete, "Get me out" button and Alt+Shift+X
- Phone app: **Family code word**, **Safety Quest** (10 quests, ranks), **Is my online friend real?**, private scams-spotted counter

## 0.5.0 (prototype)
- Phone app rebuilt for people new to tech: two big buttons, traffic-light answers read out loud, plain words
- Check a screenshot: text is read right on the phone (Tesseract.js, bundled), nothing uploaded
- "I'm worried right now": yes/no questions while a scammer is on the line, with a hang-up plan
- My Person helper mode: Call / Text My Person buttons everywhere
- New checker rules from real scam call-center patterns (fake refunds, gold/cash pickup, Telegram moves, job fees, recovery scams)
- Printable fridge card and bank-teller wallet card (English and Spanish)

## 0.4.0 (prototype)
- Phone app (installable web app) with English and Spanish, scam checker, "I got scammed" guide, red flags, read-aloud, bigger text, and Android share-to-app
- Scam Sniffer game with Spanish
- Spanish Red Flags flyer
- Open-source license, privacy promise, security policy, release and web-app workflows

## 0.3.0
- Windows report: scam-recovery guide, data-leak check, bigger text, read-aloud, print/PDF, Dozzle's Promise
- Scam Sniffer game, printable Red Flags flyer

## 0.2.0
- Disk space check and opt-in Dozzle Cleanup

## 0.1.0
- First read-only Windows checkup with built-in scam checker
