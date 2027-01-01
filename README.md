# Rreader

A desktop book reader with an index, written in [Blood](https://github.com/anomalyco/blood).

It opens **EPUB, MOBI, AZW3, PDF, Word (.docx), TXT** and HTML, and sets them all the same way: justified pages, one or two side by side, with the book's index beside them.

![Moby-Dick open at chapter 2, with the index on the left](assets/screenshot.png)

- **Index.** Taken from the book itself (EPUB navigation, Kindle NCX, PDF bookmarks, Word heading styles). A book without one gets an index built from its headings. A text file gets one from its printed contents list or from lines that look like chapter titles. Click an entry to go there; the current chapter stays marked.
- **Search.** Ignores case and accents: `corazon` finds `corazón`.
- **Your place.** Each book reopens where you left it, at any type size.
- **Type.** Adjustable size, three looks (Day, Sepia, Night), and hyphenation for books in Spanish.

## Use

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

## Build

Install Blood 0.0.30 ([releases](https://github.com/anomalyco/blood/releases)), then:

```sh
blood build -o rreader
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
BLOOD_CC=~/.local/wgpu-native/bin/wgpu-clang blood build -o rreader
```

## What it does not do

- Books with DRM do not open.
- A PDF is re-set as flowing text. Its pictures, tables and page design are not kept, and an occasional paragraph is split or joined. Scanned PDFs need OCR first.
- Links inside a book are not clickable. Use the index.
- Arabic and Hebrew books open, but their pages are not set from right to left.
- Old Word `.doc` files must be saved as `.docx` first.

## How it is put together

| Folder | Holds |
|---|---|
| `book/` | the one shape every format decodes to: blocks of styled text, and an index into them |
| `formats/` | a decoder per format; `open.blood` chooses one by the file's contents |
| `app/` | the page composer, hyphenation, search, saved places, and the window |
| `tests/` | tests, with small books made by Calibre and pdfLaTeX |
| `tools/` | the script that cuts the embedded fonts |

Settings and places are kept in `~/Library/Application Support/Rreader` on a Mac and `~/.local/share/rreader` on Linux. Set `RREADER_HOME` to keep them elsewhere.

The embedded typeface is cut from Lora, under the [SIL Open Font License](assets/OFL.txt).
