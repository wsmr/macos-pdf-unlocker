# Manual testing on macOS

Use disposable, non-sensitive PDFs. In Preview, create a password-protected copy of a test PDF using File → Export and the available permissions/encryption options (the exact dialog varies by macOS version). Make a second copy with the same password. Keep the test files outside the repository.

| Test | Expected result |
| --- | --- |
| `bash -n unlockpdfs.sh` | Exit status 0; Bash syntax is valid. |
| One protected PDF, correct password | New PDF opens in Preview without a password; original still asks for its password. |
| Two protected PDFs with same password | Both copies are created with original filenames. |
| Incorrect password | Failure is reported; no new copy is written for the locked file. |
| Already unlocked input | An unencrypted copy is exported if valid. |
| Existing output | Existing output is skipped and not overwritten. |
| Cancel file picker or password prompt | Clean cancellation; no copies are created. |
| Names with spaces and Unicode | Output names are retained. |
| Selected PDFs in different folders (if selectable in picker) | Outputs are placed alongside their respective sources. |
| Open Folder in summary | Finder opens the output folder(s). |

Compare page counts, text, images and annotations in Preview. If a document has signatures, forms, or important metadata, verify them separately. Record the macOS version and processor when reporting issues. Never attach a real bank statement or its password to an issue.
