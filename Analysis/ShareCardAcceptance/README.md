# Step 12 share-card acceptance

Validated on 2026-07-26 with an iPhone 17 Pro simulator running iOS 26.5.

## Photo cover

- Opened the exhibition detail toolbar share action.
- The photo was resolved through `CoverSourceResolver`, preloaded from PhotoKit, and then rendered.
- The system share sheet received a local PNG and `Save Image` was exercised.
- Sample: `photo-cover-share-card.png`
- Pixel dimensions: 1080 × 1920
- SHA-256: `2838e42078dd5e990fc672f8aa898348e5d9620b5c9676b8a9b520b2030182e3`

## Generated cover

- Opened the same detail toolbar share action for an exhibition without photos.
- The generated cover was rendered directly as SwiftUI content.
- The system share sheet received a local PNG and `Save Image` was exercised.
- Sample: `generated-cover-share-card.png`
- Pixel dimensions: 1080 × 1920
- SHA-256: `e4041270695484b6776f563ae34edae1246eb6b709ad798f2fa2728e97dcbcb9`

Both samples use the plain Step 12 layout: warm-white background, cover, exhibition title,
venue, and visit date. Rating and public review are intentionally absent.
