---
name: screens
description: Download the UI test screenshots of the latest CI run on this branch into build/screens/ and look at them. Use to see changed screens, since there is no simulator on Windows.
---

1. Latest run for this branch:
   `gh run list --workflow ios.yml --branch "$(git branch --show-current)" --limit 1 --json databaseId,conclusion`
2. Download its screenshots artifact:
   `rm -rf build/screens && gh run download <id> --name screenshots --dir build/screens`
   (If there is no `screenshots` artifact, the UI tests did not run or attached nothing: check the run log.)
3. `ls build/screens` and look at each image of a changed screen with the Read tool.
4. Report, per screen: what it shows, anything clipped, overlapping, untranslated (raw keys), or off the design guide. `build/` is gitignored; never commit screenshots.
