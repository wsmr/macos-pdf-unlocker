#!/bin/bash
# Batch unlock PDFs using only the built-in macOS PDFKit framework.
# Original files are never changed. No password is stored or passed on the command line.
set -e
umask 077
/usr/bin/osascript <<'APPLESCRIPT'
use framework "Foundation"
use framework "PDFKit"
use scripting additions

on run
    try
        set chosenFiles to choose file with prompt "Select one or more PDF files (hold Command to select multiple):" of type {"com.adobe.pdf", "pdf"} with multiple selections allowed
        set passwordText to text returned of (display dialog "Enter the PDF password (used for all selected files):" default answer "" with hidden answer buttons {"Cancel", "Unlock"} default button "Unlock" cancel button "Cancel")
    on error errorMessage number errorNumber
        if errorNumber is -128 then return "Cancelled. No files changed."
        error errorMessage number errorNumber
    end try
    set fm to current application's NSFileManager's defaultManager()
    set doneCount to 0
    set skipCount to 0
    set failCount to 0
    set outputFolders to {}
    repeat with selectedFile in chosenFiles
        set inputPath to POSIX path of (contents of selectedFile)
        set pathObject to current application's NSString's stringWithString:inputPath
        set fileName to (pathObject's lastPathComponent()) as text
        set sourcePath to (pathObject's stringByDeletingLastPathComponent()) as text
        set outputPath to sourcePath & "/Unlocked"
        set targetPath to outputPath & "/" & fileName
        try
            do shell script "/bin/mkdir -p -m 700 " & quoted form of outputPath
            if (fm's fileExistsAtPath:targetPath) as boolean then
                set skipCount to skipCount + 1
                log ("Skipped (already exists): " & fileName)
            else
                my unlockOne(inputPath, targetPath, passwordText)
                set doneCount to doneCount + 1
                log ("Unlocked: " & fileName)
            end if
            if outputPath is not in outputFolders then set end of outputFolders to outputPath
        on error errorMessage
            set failCount to failCount + 1
            log ("Failed: " & fileName & " - " & errorMessage)
        end try
    end repeat
    set passwordText to ""
    set summaryText to "Unlocked: " & doneCount & linefeed & "Skipped: " & skipCount & linefeed & "Failed: " & failCount & linefeed & linefeed & "Original PDFs were not changed."
    if failCount > 0 then set summaryText to summaryText & linefeed & "See Terminal for failed filenames."
    if (count of outputFolders) > 0 then
        set resultDialog to display dialog summaryText buttons {"Done", "Open Folder"} default button "Open Folder"
        if button returned of resultDialog is "Open Folder" then
            repeat with folderPath in outputFolders
                do shell script "/usr/bin/open " & quoted form of (contents of folderPath)
            end repeat
        end if
    else
        display dialog summaryText buttons {"Done"} default button "Done"
    end if
end run

on unlockOne(inputPath, targetPath, passwordText)
    set inputURL to current application's NSURL's fileURLWithPath:inputPath
    set pdfDoc to current application's PDFDocument's alloc()'s initWithURL:inputURL
    if pdfDoc is missing value then error "Cannot read PDF."
    if (pdfDoc's isLocked()) as boolean then
        if not ((pdfDoc's unlockWithPassword:passwordText) as boolean) then error "Incorrect password or unsupported encryption."
    end if
    set pageTotal to (pdfDoc's pageCount()) as integer
    if pageTotal = 0 then error "No readable pages."
    set emptyOptions to current application's NSDictionary's dictionary()
    set pdfData to pdfDoc's dataRepresentationWithOptions:emptyOptions
    if pdfData is missing value then error "Cannot export PDF."
    set checkDoc to current application's PDFDocument's alloc()'s initWithData:pdfData
    if checkDoc is missing value then error "Export could not be verified."
    if (checkDoc's isEncrypted()) as boolean then
        -- Some PDFKit versions preserve encryption on direct export.
        -- Rebuild the pages into a new document in that case.
        set cleanDoc to current application's PDFDocument's alloc()'s init()
        repeat with pageIndex from 0 to (pageTotal - 1)
            set onePage to pdfDoc's pageAtIndex:pageIndex
            (cleanDoc's insertPage:onePage atIndex:pageIndex)
        end repeat
        set pdfData to cleanDoc's dataRepresentationWithOptions:emptyOptions
        if pdfData is missing value then error "Cannot rebuild PDF."
        set checkDoc to current application's PDFDocument's alloc()'s initWithData:pdfData
        if checkDoc is missing value then error "Rebuilt export could not be verified."
        if (checkDoc's isEncrypted()) as boolean then error "Export is still encrypted; no copy saved."
        log "Rebuilt PDF pages; document-level metadata may differ."
    end if
    if ((checkDoc's pageCount()) as integer) is not pageTotal then error "Export page count mismatch; no copy saved."
    -- Write without overwriting an existing file (NSDataWritingWithoutOverwriting = 2).
    set outputURL to current application's NSURL's fileURLWithPath:targetPath
    set writeOK to pdfData's writeToURL:outputURL options:2 |error|:(missing value)
    if not (writeOK as boolean) then error "Cannot save output file."
end unlockOne
APPLESCRIPT
