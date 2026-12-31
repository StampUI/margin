# Homebrew cask

The app updates itself, so the cask says `auto_updates true` and `brew upgrade` leaves it alone.

1. Run `scripts/release.sh` with a Developer ID and a notary profile, then upload the DMG to the GitHub release `v<version>`.
2. Put the `version` and `sha256` lines it prints into `margin.rb`.
3. Copy `margin.rb` to `Casks/margin.rb` in the `StampUI/homebrew-tap` repository, so `brew install --cask stampui/tap/margin` works.
