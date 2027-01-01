# developer tasks for xmake-sv-devel
set shell := ["bash", "-cu"]

default:
    @just --list

# install the addon into the xmake global directory
install:
    xmake addon --install .

# list installed xmake addons
list:
    xmake addon --list

# run the test suite
test *args:
    xmake l tests/run.lua {{ args }}

# format Lua and xmake files
format:
    stylua src tests addon.lua xmake.lua

# check formatting without changing files
format-check:
    stylua --check src tests addon.lua xmake.lua

# remove local build and test output
clean:
    rm -rf build
