# V1 Physical-Device Acceptance Script

Run on a signed iPhone build using the `v1-plain` tag. Begin from a fresh install unless a case explicitly asks for prior data. Record device model, iOS build, App commit, pass/fail, and screenshots or screen recordings for every case.

## A. Camera capture chain

### Steps

1. Open the central Record action and choose **Camera**.
2. Grant add-only access when prompted.
3. Capture a clearly identifiable poster or exhibition image and accept the photo.
4. Confirm the form opens, shows one photo reference, and pre-fills a visit date when PhotoKit supplies a creation date.
5. Enter exhibition title and venue, advance to confirmation, inspect the resolved photo cover, and save.
6. Open the new detail, inspect the gallery, terminate the App, relaunch, and inspect it again.
7. Open Photos and confirm the captured original exists there.

### Pass standard

- Camera UI and permission prompt are usable; denial produces a recoverable App error and leaves manual entry available.
- The original is stored once in Photos, the App stores a local identifier only, and the reference survives relaunch.
- Detail/gallery/cover resolve the same asset without an App-private image copy.

## B1. PhotosPicker full-access chain

### Steps

1. With full Photos access, open Record → **Choose from Photos**.
2. Select three images in a known order, including two from one calendar day and one from another.
3. Confirm the form reports three references and the visit date uses the modal calendar day.
4. Override the date manually, complete title/venue, and save.
5. Verify list, wall, detail gallery order, and persistence after relaunch.

### Pass standard

- All selected identifiers are retained in picker order; no binary original is stored by the App.
- Modal-day prefill is correct, remains editable, and the saved override survives relaunch.
- The first ordered photo is the cover when no explicit cover is set.

## B2. PhotosPicker limited-access chain

### Steps

1. Set Photos permission to **Limited** and initially expose only one image.
2. Open Record → PhotosPicker and choose an image outside the current allowed set.
3. Follow the App's limited-library management prompt and add the chosen asset.
4. Retry/continue until the form receives the identifier, then save.
5. Revoke that asset from the limited set in system Settings and return to the App.

### Pass standard

- The App never silently saves an identifier it cannot subsequently fetch.
- Limited-library expansion preserves the user's selection and succeeds as one batch.
- Revocation produces the shared unavailable placeholder/status without deleting the reference; manual creation remains available.

## C. Clipboard image on a physical device

### Steps

1. Copy an image in another App.
2. Enter the creation flow and observe the optional **Paste as cover** entry.
3. Verify entering the flow alone does not trigger the system paste-access prompt.
4. Tap the paste action, approve the system prompt if shown, and complete creation.
5. Confirm the pasted image is added to Photos, becomes the explicit cover, and survives relaunch.

### Pass standard

- Detection does not read the clipboard or prompt before explicit user action.
- One explicit tap performs the read, PhotoKit add-only write, reference creation, and user-specified cover assignment.
- No App-private original image file persists.

## D. Search on a physical device

### Steps

1. Create records whose titles and venues exercise case, width, accents, whitespace, and venue aliases.
2. In History list mode, search by a normalized title fragment, canonical venue fragment, and alias fragment.
3. Stack status, venue, and rating filters while the search remains active.
4. Clear filters, then clear search.

### Pass standard

- Normalized title/canonical/alias fragments match expected records on device.
- Search and filters compose without dropping or duplicating rows.
- Clearing filters preserves the search; clearing search restores the complete list.

## E. Pinch, paging, chrome, and artwork-note gestures

### Steps

1. Open a detail containing at least three valid photos and enter full-screen viewing from the middle item.
2. Swipe left and right across item boundaries.
3. Pinch beyond 1×, pan while zoomed, then pinch back to 1×.
4. Single-tap to hide and restore chrome.
5. Edit the current photo's one-line artwork note, move to another photo, return, dismiss, and relaunch.

### Pass standard

- Horizontal paging is stable at 1× and does not fight the zoomed pan gesture.
- Pinch scale and pan remain bounded; returning to 1× restores paging behavior.
- Single-tap changes only chrome visibility.
- The note belongs to the intended photo and persists across paging, dismissal, and relaunch.

## F. Backfill with manual input and queue completion

### Steps

1. From Profile → **Backfill past exhibitions**, select photos spanning two calendar days.
2. Confirm the selection groups into two review groups.
3. Leave title or venue blank in the first group and create it as a needs-review draft.
4. Enter complete title and venue manually for the second group and create it as complete.
5. Open Profile → **Needs Review**, verify the badge/count and first group's existing date/photo count.
6. Open that draft, fill title and venue manually in the shared form, and finish organization.
7. Verify the queue empties, annual statistics increase by one, and updated title/venue appear in list and wall.
8. Backfill another blank draft, return to the queue, swipe Delete, confirm, and verify the original remains in Photos.

### Pass standard

- Calendar-day grouping and group order are correct in the device time zone.
- Blank data maps only to needs review; complete data maps only to complete.
- Completion updates the original record instead of creating a duplicate, reuses normalized venues, and enters statistics immediately.
- Deletion removes the exhibition's App photo references and cover relationship but not the Photos asset.

## G1. Hanging method T1 device re-verification

### Steps

1. Prepare one year with at least 12 mixed photo/generated covers and one clear highest-rated exhibition.
2. Open the wall at a fixed device orientation and record year, room ordinal, wall seed, card order, featured item, and screenshot.
3. Terminate and relaunch without rerolling.

### Pass standard

- Ordered records map one-to-one into wall items; the expected highest-rated item is featured.
- Generated cards receive each placement's visible viewport aspect ratio; photo cards retain their measured display ratio.
- Relaunch reproduces the same plan and visible arrangement for the recorded seed.

## G2. Hanging method T2 device re-verification

### Steps

1. From the T1 state, tap **Change hanging method** once.
2. Record the new wall seed and screenshot; compare it with T1.
3. Confirm no exhibition generated-cover seed changed.
4. Terminate/relaunch and compare with the T2 screenshot.
5. Switch to another year and back.

### Pass standard

- Wall seed changes and produces a different valid layout without changing cover seeds or record order.
- Relaunch reproduces T2 exactly for the same device width and seed.
- Year switching restores each year's independent persisted wall state.
