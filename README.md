# macOS PDF Unlocker

A lightweight, native macOS utility for creating password-free copies of PDF files you own or are authorized to unlock. Select multiple PDFs, enter their existing password once, and save unlocked copies without changing the originals.

No Homebrew, QPDF, Python, or Xcode is needed to **run** the utility. It uses macOS's built-in `osascript`, AppleScript, Foundation and PDFKit.

## Features

- Native macOS file picker with multiple PDF selection (hold Command).
- One masked password prompt per batch; the selected protected PDFs must share a password.
- Local, offline processing; no uploads or network requests.
- Saves copies in an `Unlocked` folder alongside the selected files, retaining their filenames.
- Skips existing output files rather than overwriting them.
- Checks exported PDFs for encryption and matching page counts before saving.
- Displays a completion summary and offers to open the output folders in Finder.
- Handles cancellation without treating it as an error.

## Requirements

- macOS with its built-in AppleScript and PDFKit frameworks and a graphical desktop session.
- The correct password for each protected PDF in the selected batch.

Intended for Apple silicon and Intel Macs. Compatibility across macOS versions has not been runtime-tested for this release.

## Getting started

Download the repository as a ZIP from GitHub (Code → Download ZIP), extract it and open Terminal in the extracted folder. Or, if Git is already available, clone it:

```sh
git clone https://github.com/wsmr/macos-pdf-unlocker.git
cd macos-pdf-unlocker
```

Run the script:

```sh
bash unlockpdfs.sh
```

Alternatively, make it executable and run directly:

```sh
chmod +x unlockpdfs.sh
./unlockpdfs.sh
```

1. Choose one or more PDF files. Hold **Command (⌘)** to select several files.
2. Enter their existing PDF password and click **Unlock**.
3. Review the completion summary. Click **Open Folder** to locate the results.

For files with different passwords, run the script separately for each group.

## Example

```text
Documents/
└── Statements/
    ├── statement-01.pdf
    ├── statement-02.pdf
    └── Unlocked/
        ├── statement-01.pdf
        └── statement-02.pdf
```

The originals remain password-protected if they were protected before processing. If selected files are in different folders, each source folder gets its own `Unlocked` subfolder.

## How it works

The Bash wrapper invokes AppleScript through `/usr/bin/osascript`. PDFKit opens the source, unlocks it with the supplied password if needed, and exports a new PDF representation. If a direct export remains encrypted, the script attempts to rebuild the pages in a fresh PDF document. It verifies that the exported document is unencrypted and has the same page count before writing a new file. Existing output paths are not overwritten.

Apple API references: [PDFDocument](https://developer.apple.com/documentation/pdfkit/pdfdocument), [unlock(withPassword:)](https://developer.apple.com/documentation/pdfkit/pdfdocument/unlock(withpassword:)), [dataRepresentation(options:)](https://developer.apple.com/documentation/pdfkit/pdfdocument/datarepresentation(options:)).

## Privacy and limitations

- The password is entered in a masked dialog, not as a command-line argument; the script does not intentionally save it. It is held in memory during processing.
- Unlocked copies are no longer protected by a PDF password. Store them in a private folder and use FileVault or other appropriate storage protection. Avoid shared or automatically synced folders for confidential documents.
- PDFKit may rewrite metadata, forms, bookmarks, or signatures, particularly if a page rebuild is needed. The script checks encryption and page count, not full visual or structural fidelity. Keep original PDFs and inspect the copies before relying on them.
- This is not a password recovery or cracking tool. Use only with files you have permission to modify.
- Some PDF encryption formats or malformed files may fail. See Terminal for per-file error messages.
- No bank statements, passwords, or personal data are included in this repository. Do not commit confidential PDFs or screenshots.

## Troubleshooting

| Problem | What to do |
| --- | --- |
| Incorrect password | Check the password; process different-password files in separate batches. |
| Existing file skipped | Move or rename the existing unlocked copy if you want a new export. |
| File picker cancelled | Run the script again when ready. |
| Cannot save | Select files in a writable location and check macOS file access permissions. |
| Export still encrypted | Keep the original; PDFKit could not produce a verified unencrypted copy. |

## Testing

The Bash wrapper can be syntax-checked with `bash -n unlockpdfs.sh`. The AppleScript/PDFKit path requires a real macOS desktop session; see [TESTING.md](TESTING.md) for a manual verification checklist. No runtime test claim is made for this release.
