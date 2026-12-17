#!/bin/sh
# Xcode Cloud: the Xcode project is not in git (CLAUDE.md, "The project file is generated"),
# so make it from ios/project.yml right after the clone. Xcode Cloud runs this from ios/ci_scripts.
set -e
brew install xcodegen
cd "$CI_PRIMARY_REPOSITORY_PATH/ios"
xcodegen generate
