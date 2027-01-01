# Rreader

A book reader with an index for Android, written in [Blood](https://github.com/anomalyco/blood). There is a desktop version too.

It opens **EPUB, MOBI, AZW3, PDF, Word (.docx), TXT** and HTML, and sets them all the same way.

![Moby-Dick on a phone: the index, a page, and a page at night](assets/phone.png)

- **Index.** Taken from the book itself (EPUB navigation, Kindle NCX, PDF bookmarks, Word heading styles). A book without one gets an index built from its headings. A text file gets one from its printed contents list or from lines that look like chapter titles. Tap an entry to go there; the current chapter stays marked.
- **Search.** Ignores case and accents: `corazon` finds `corazón`.
- **Your place.** Each book reopens where you left it, at any type size.
- **Type.** Adjustable size, three looks (Day, Sepia, Night), and hyphenation for books in Spanish.

## On Android

Needs Android 9 or newer, a 64-bit ARM phone or tablet, and Vulkan 1.1.

Copy `rreader.apk` to the phone and open it; Android asks once for permission to install apps from that source. Each run of the [Android workflow](../../actions/workflows/android.yml) keeps an APK as `rreader-apk` (downloading it needs a GitHub account).

Tap **Open a book**, or open or share a book from another app and choose Rreader. The app keeps its own copy, so the book still opens if the original moves. **Remove** deletes that copy only.

| Touch | Does |
|---|---|
| right two thirds of the page, or swipe left | next page |
| left third, or swipe right | previous page |
| Index | chapters and search |
| A− / A+ | smaller / larger type |
| Day | change the look: Day, Sepia, Night |
| Android's Back | closes the index, then the book |

To build the APK, install Blood 0.0.30, the Android SDK (platform 35, build tools 35) and the NDK, and run `android/build.sh`. The APK is signed with the debug key in this repository, which anyone can use: make your own key before giving the app to other people.

## On a computer

```sh
rreader                 # your recent books, and a folder to pick from
rreader book.epub       # open a book
rreader ~/Books         # pick from a folder
rreader --text book.pdf # print the decoded book, without a window
```

| Key | Does |
|---|---|
| → ↓ Space PageDown | next page |
| ← ↑ Shift+Space PageUp | previous page |
| Home / End | start / end of the book |
| Backspace | back to where you were before a jump |
| Ctrl+F | search |
| Ctrl+I | show or hide the index |
| Ctrl+= / Ctrl+- | larger / smaller type |
| Ctrl+D | change the look |
| Ctrl+O | your books |

On a Mac, use Cmd in place of Ctrl. The mouse wheel turns pages, and a click on the progress line goes to that point.

### Build

Install Blood 0.0.30 ([releases](https://github.com/anomalyco/blood/releases)), then:

```sh
blood build desktop.main -o rreader
blood test
```

**macOS 15 or newer, Apple silicon:** needs the Xcode Command Line Tools 16.3 or newer.

**Linux:** needs Clang 19, a Vulkan driver, and some development packages. On Ubuntu:

```sh
sudo apt install clang-19 lld-19 libwayland-dev wayland-protocols libxkbcommon-dev libxkbcommon-x11-dev \
  'libxcb*-dev' libx11-xcb-dev libvulkan-dev libfontconfig-dev libfreetype-dev libharfbuzz-dev
```

It also needs [wgpu-native v29](https://github.com/gfx-rs/wgpu-native/releases/tag/v29.0.1.1), unpacked into `~/.local/wgpu-native`, and a small Clang wrapper that points to it:

```sh
mkdir -p ~/.local/wgpu-native/bin
cat > ~/.local/wgpu-native/bin/wgpu-clang <<'EOF'
#!/bin/sh
prefix="$HOME/.local/wgpu-native"
exec clang-19 -DUI_LINUX_HAS_WGPU=1 -I"$prefix/include" -L"$prefix/lib" -Wl,-rpath,"$prefix/lib" "$@"
EOF
chmod +x ~/.local/wgpu-native/bin/wgpu-clang
BLOOD_CC=~/.local/wgpu-native/bin/wgpu-clang blood build desktop.main -o rreader
```

## What it does not do

- Books with DRM do not open.
- A PDF is re-set as flowing text. Its pictures, tables and page design are not kept, and an occasional paragraph is split or joined. Scanned PDFs need OCR first.
- Links inside a book are not clickable. Use the index.
- Arabic and Hebrew books open, but their pages are not set from right to left.
- Screen readers such as TalkBack cannot read the pages or buttons.
- Old Word `.doc` files must be saved as `.docx` first.

## How it is put together

| Folder | Holds |
|---|---|
| `core/book/` | the one shape every format decodes to: blocks of styled text, and an index into them |
| `core/formats/` | a decoder per format; `open.blood` chooses one by the file's contents |
| `core/app/` | the page composer, hyphenation, search, saved places, and the screens |
| `core/tests/` | tests, with small books made by Calibre and pdfLaTeX |
| `android/` | the Android app: `phone.blood`, a small Java activity, and the scripts that build and try it |
| `desktop/` | the desktop window |
| `tools/` | the script that cuts the fonts |

On a computer, settings and places are kept in `~/Library/Application Support/Rreader` on a Mac and `~/.local/share/rreader` on Linux. Set `RREADER_HOME` to keep them elsewhere.

The typeface is cut from Lora, under the [SIL Open Font License](assets/OFL.txt).
