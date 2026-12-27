# Submitting NightFin to the App Store

Follow these in order. Apple's pages are current as of December 26, 2026. Button names can change a little.

Nothing here has been sent to Apple. You do every step that signs, pays, publishes, or submits.

## What's in this folder

| Folder | What it's for |
| --- | --- |
| `listing/` | Text to paste into App Store Connect |
| `screenshots/` | Eight 4K screenshots with headlines, in upload order. `plain/` has the same screens without them |
| `ads/` | Three ads in five shapes each, plus a profile header and the icon |
| `review/` | Notes for Apple's reviewers, and the demo mode request |
| `launch/` | Posts and a press email for launch day |
| `site/` | The website Apple asks for: home, privacy, and support |
| `build/AppStore/video/` (outside this folder) | The App Store preview, plus square and vertical video ads |

The videos aren't in GitHub because they're large. `make store` rebuilds everything, including them.

## Before you submit

Don't skip these. They decide whether Apple approves the app and whether strangers can use it.

- [ ] **Play real TV episodes on your Apple TV.** Your library had none on December 26, so shows have only been tested with made-up ones. Let one episode run into the next. If you'd rather not wait, take shows out of the listing and screenshots 4 and 7.
- [ ] **Play one HDR movie on your Apple TV** and check that your TV switches to HDR. The listing promises it.
- [ ] **Check surround sound, and switch audio and subtitles during a real movie** ([issue 12](https://github.com/jonahr4/JellyTV/issues/12)).
- [ ] **Fix lower streaming quality, or accept it.** It fails on your server ([issue 30](https://github.com/jonahr4/JellyTV/issues/30)). The app is meant to go back to Original when that happens, but that hasn't been checked on a real server.
- [ ] **Have two or three other people try it** with TestFlight (step 6). It has only ever run against one server.
- [ ] **Check the name.** On December 26, no app called NightFin turned up in a US App Store search. Search [the US trademark database](https://tmsearch.uspto.gov) for "NightFin" too.

## 1. Get your account ready

1. Sign in at [App Store Connect](https://appstoreconnect.apple.com). You need a paid Apple Developer Program membership.
2. Open **Business** and accept any agreement that's waiting. You can't add an app until you do.
3. Decide on a price:
   - **Free for version 1 (my suggestion).** It has only been tested with one server, and early reviews stick. You can charge later.
   - **Paid up front.** Also accept the Paid Apps Agreement and add your bank and tax details in **Business**. Apple keeps a share. Look into the [Small Business Program](https://developer.apple.com/app-store/small-business-program/), which lowers it.
   - **Free with a one-time unlock.** This needs new code first.
4. **Read this before you sell in Europe.** Apple asks if you're a "trader" under EU law. If you are, your address or P.O. box, phone number, and email appear on your App Store page there. Charging money is one of the signs that you are. You can also leave out the EU's 27 countries in step 5.

## 2. Put the website online

Apple requires a support page and a privacy page that work.

1. On GitHub, open the repo's **Settings**, then **Pages**. Under **Source**, choose **GitHub Actions**.
2. Open **Actions**, choose **Website**, then **Run workflow**.
3. Check that these open:
   - `https://jonahr4.github.io/JellyTV/`
   - `https://jonahr4.github.io/JellyTV/privacy.html`
   - `https://jonahr4.github.io/JellyTV/support.html`

**Add a contact email.** Apple says the support page must lead to real contact information. It only links to GitHub issues now, because I didn't want to publish your email without asking. A separate address just for the app is a good idea. Add it to `scripts/make-site.py`, run that script, commit the change, and run the workflow again.

## 3. Ask Apple about the demo

Apple wants a demo account, or approval in advance to use a demo mode instead. NightFin has the demo ("Try the Demo" on the first screen).

1. Go to [Contact Us](https://developer.apple.com/contact/) and find the App Review topic.
2. Paste `review/demo-mode-request.txt`.
3. Keep the reply. If they say no, you'll need a small Jellyfin server online that they can sign in to, with videos you have the rights to.

## 4. Create the app

In App Store Connect, open **Apps**, click **+**, then **New App**.

| Field | Enter |
| --- | --- |
| Platforms | tvOS only |
| Name | NightFin |
| Primary language | English (U.S.) |
| Bundle ID | `com.jonahrothman.jellytv` |
| SKU | `nightfin-tvos` |
| User access | Full Access |

The bundle ID can't change after you upload a build. Customers don't see it on the App Store page, so the old name is fine. If it isn't in the list, add it under [Identifiers](https://developer.apple.com/account/resources/identifiers/list) first.

## 5. Fill in the app's details

**App Information**

| Field | Enter |
| --- | --- |
| Subtitle | `listing/subtitle.txt` |
| Primary category | Entertainment |
| Secondary category | Photo & Video |
| License agreement | Apple's standard one |

- **Content rights:** Apple asks if the app shows or accesses third-party content. People's own libraries can include it, so "Yes" looks like the honest answer to me. That answer also says you have the rights you need, so read it carefully. It's your legal statement, not mine.
- **Age rating:** answer **No** or **None** to everything. The app has no web browser, chat, social features, ads, or gambling, and the demo is mild. Apple's table puts that at 4+. If a question asks about people's own movies, answer for what the app does today.

**App Privacy**

- Privacy policy URL: `https://jonahr4.github.io/JellyTV/privacy.html`
- Apple TV privacy policy: paste all of `App/PrivacyPolicy.txt`. tvOS apps need the full text, not just a link.
- Click **Get Started**, choose **No, we do not collect data from this app**, then **Publish**. This is true today. If you ever add analytics or crash reports, it has to change.

**Pricing and Availability**

- Set your price, then choose countries. China needs extra government paperwork for some apps, so leaving it out is simplest.

## 6. Upload the build

Merge the App Store pull request first, then pull `main`. Sign in to your Apple account in Xcode once, under **Settings**, then **Accounts**.

Build it. This sends nothing:

```bash
make archive
```

Send it to App Store Connect. This does **not** submit it for review:

```bash
make upload
```

If the upload complains about signing, run `open build/NightFin.xcarchive`, then choose **Distribute App** and **App Store Connect** in the Xcode window.

Apple takes a while to process the build, then emails you. Encryption questions are already answered in the build.

**Test it with TestFlight now.** Open **TestFlight**, create an internal group, and add yourself. Install it on your Apple TV from the TestFlight app and use it for a few days. To invite people outside your account, make an external group, which needs a quick check by Apple.

## 7. Fill in version 1.0.0

Open the tvOS version in the sidebar.

| Field | Enter |
| --- | --- |
| App preview | `build/AppStore/video/app-preview.mp4` |
| Screenshots | `screenshots/01` to `08`, in order |
| Promotional text | `listing/promotional-text.txt` |
| Description | `listing/description.txt` |
| Keywords | `listing/keywords.txt` |
| Support URL | `https://jonahr4.github.io/JellyTV/support.html` |
| Marketing URL | `https://jonahr4.github.io/JellyTV/` |
| Version | 1.0.0 |
| Copyright | 2026 Jonah Rothman |
| Build | The one you uploaded |

After the preview uploads, pick its poster frame. The movie page, about 9 seconds in, looks best.

**App Review Information**

- **Sign-in required:** turn it off. NightFin has no accounts of its own.
- **Contact:** your name, phone number, and email. Customers don't see these. Start the phone number with +1.
- **Notes:** paste `review/notes.txt`. If Apple approved the demo in step 3, add a line saying so, with the date.

**Version release:** choose **Manually release this version**, so you pick launch day.

## 8. Submit

1. Run the last check:
   ```bash
   scripts/check-store.py
   ```
2. In App Store Connect, click **Add for Review**, fix anything it flags, then click **Submit for Review**.

## If Apple says no

It's common, and usually fixable. Send me the message and I'll help. The likely ones:

| Reason | What to do |
| --- | --- |
| 2.1, they couldn't test it | Point to **Try the Demo** and your approval from step 3 |
| 2.3.3, screenshots | Swap in `screenshots/plain/` |
| 2.3.7, "Jellyfin" in the subtitle | Change it to `Your movie library, on TV` |
| 5.2, rights to content | Explain that the app plays only the user's own files and includes no movies |
| Unencrypted connections | Point to the network section of the review notes |

## 9. Launch day

1. Click **Release This Version**.
2. Copy the App Store link into `launch/posts.md`, then post.
3. Get Apple's official badge from [App Store Marketing Tools](https://toolbox.marketingtools.apple.com) and use it next to the ads. Don't redraw it. The ads have no badge yet, because it should only appear once the app is live.
4. Watch the GitHub issues for the first week.

## Words to avoid

You asked for the iTunes feel, and that's the main message: "That movie store feel." Keep the word "iTunes" out of the listing, keywords, and ads. Apple rejects apps that borrow its names or look too much like its own apps. These are safe:

- "A native app for Apple TV"
- "At home on Apple TV"
- "That movie store feel"
- "The player you already know"

Skip "Made for Apple TV" too, since it sounds like Apple's licensing badges. When an ad names Apple TV, keep the small trademark line at the bottom.
