#!/bin/bash
# Batch unlock PDFs using only the built-in macOS PDFKit framework.
# Original files are never changed. No password is stored or passed on the command line.
set -e
umask 077
/usr/bin/osascript <<'APPLESCRIPT'
use framework "Foundation"
use framework "AppKit"
use framework "PDFKit"
use scripting additions

-- Temporary UI references; cleared when the password dialog closes.
property maskedField : missing value
property visibleField : missing value
property passwordWindow : missing value
property passwordIsVisible : false

on run
    try
        set chosenFiles to choose file with prompt "Select one or more PDF files (hold Command to select multiple):" of type {"com.adobe.pdf", "pdf"} with multiple selections allowed
        set passwordText to my promptForPassword()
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

-- Native AppKit alert with a secure field and a reveal/hide button.
on promptForPassword()
    set passwordIsVisible to false
    set appObject to current application's NSApplication's sharedApplication()
    appObject's setActivationPolicy:1 -- NSApplicationActivationPolicyAccessory
    set alertObject to current application's NSAlert's alloc()'s init()
    alertObject's setAlertStyle:1 -- NSAlertStyleInformational
    alertObject's setMessageText:"PDF Unlocker"
    alertObject's setInformativeText:"Enter the PDF password (used for all selected files):"
    alertObject's addButtonWithTitle:"Unlock"
    set cancelButton to alertObject's addButtonWithTitle:"Cancel"
    cancelButton's setKeyEquivalent:(character id 27)

    set accessory to current application's NSView's alloc()'s initWithFrame:{{0, 0}, {360, 32}}
    set maskedField to current application's NSSecureTextField's alloc()'s initWithFrame:{{0, 4}, {298, 24}}
    set visibleField to current application's NSTextField's alloc()'s initWithFrame:{{0, 4}, {298, 24}}
    maskedField's setPlaceholderString:"PDF password"
    visibleField's setPlaceholderString:"PDF password"
    visibleField's setHidden:true
    accessory's addSubview:maskedField
    accessory's addSubview:visibleField

    set eyeButton to current application's NSButton's alloc()'s initWithFrame:{{304, 1}, {56, 30}}
    eyeButton's setBezelStyle:1 -- NSBezelStyleRounded
    eyeButton's setTarget:me
    eyeButton's setAction:"togglePasswordVisibility:"
    my updateEyeButton(eyeButton)
    accessory's addSubview:eyeButton
    alertObject's setAccessoryView:accessory
    alertObject's layout()
    set passwordWindow to alertObject's window()
    passwordWindow's setInitialFirstResponder:maskedField
    passwordWindow's makeFirstResponder:maskedField
    appObject's activateIgnoringOtherApps:true

    try
        set modalResult to (alertObject's runModal()) as integer
        if modalResult is not 1000 then error "User cancelled." number -128
        -- End field editing before reading the final value.
        passwordWindow's makeFirstResponder:(missing value)
        if passwordIsVisible then
            set enteredPassword to (visibleField's stringValue()) as text
        else
            set enteredPassword to (maskedField's stringValue()) as text
        end if
    on error errorMessage number errorNumber
        my clearPasswordUI()
        error errorMessage number errorNumber
    end try
    my clearPasswordUI()
    return enteredPassword
end promptForPassword

on togglePasswordVisibility:sender
    -- Commit the current field editor before moving the text to the other field.
    passwordWindow's makeFirstResponder:(missing value)
    if passwordIsVisible then
        maskedField's setStringValue:(visibleField's stringValue())
        visibleField's setStringValue:""
        visibleField's setHidden:true
        maskedField's setHidden:false
        set passwordIsVisible to false
        passwordWindow's makeFirstResponder:maskedField
    else
        visibleField's setStringValue:(maskedField's stringValue())
        maskedField's setStringValue:""
        maskedField's setHidden:true
        visibleField's setHidden:false
        set passwordIsVisible to true
        passwordWindow's makeFirstResponder:visibleField
    end if
    my updateEyeButton(sender)
end togglePasswordVisibility:

on updateEyeButton(theButton)
    if passwordIsVisible then
        set symbolName to "eye.slash"
        set buttonTitle to "Hide"
        set buttonHelp to "Hide password"
    else
        set symbolName to "eye"
        set buttonTitle to "Show"
        set buttonHelp to "Show password"
    end if
    -- SF Symbols are available on macOS 11+; otherwise use a text button.
    set eyeImage to missing value
    try
        set eyeImage to current application's NSImage's imageWithSystemSymbolName:symbolName accessibilityDescription:buttonHelp
    end try
    if eyeImage is missing value then
        theButton's setImage:(missing value)
        theButton's setTitle:buttonTitle
        theButton's setImagePosition:0 -- NSNoImage
    else
        theButton's setTitle:""
        theButton's setImage:eyeImage
        theButton's setImagePosition:1 -- NSImageOnly
    end if
    theButton's setToolTip:buttonHelp
    try
        theButton's setAccessibilityLabel:buttonHelp
    end try
end updateEyeButton

on clearPasswordUI()
    -- Clear UI fields and drop references; password is never intentionally saved.
    if maskedField is not missing value then maskedField's setStringValue:""
    if visibleField is not missing value then visibleField's setStringValue:""
    set maskedField to missing value
    set visibleField to missing value
    set passwordWindow to missing value
    set passwordIsVisible to false
end clearPasswordUI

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
