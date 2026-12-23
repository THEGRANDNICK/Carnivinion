#!/bin/sh
# Xcode Cloud: the Xcode project is not in git (CLAUDE.md, "The project file is generated"),
# so make it from ios/project.yml right after the clone. Xcode Cloud runs this from ios/ci_scripts.
set -e
brew install xcodegen
cd "$CI_PRIMARY_REPOSITORY_PATH/ios"
# the pull request whose merge started this build, for the version shown in the app; stays empty without one
pr=$(git log -1 --format=%s | sed -n 's/^Merge pull request #\([0-9]*\) .*/\1/p')
sed -i.bak "s/PULL_REQUEST: \"\"/PULL_REQUEST: \"$pr\"/" project.yml
xcodegen generate
