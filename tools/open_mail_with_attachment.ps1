param(
    [Parameter(Mandatory = $true)]
    [string]$To,
    [Parameter(Mandatory = $true)]
    [string]$AttachmentPath,
    [string]$Subject = 'APK build',
    [string]$Body = 'Please send attached APK.'
)

$ErrorActionPreference = 'Stop'

if (-not (Test-Path -LiteralPath $AttachmentPath)) {
    throw "Attachment not found: $AttachmentPath"
}

$code = @'
using System;
using System.Runtime.InteropServices;

public static class NativeMapi
{
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Ansi)]
    public struct MapiRecipDesc
    {
        public int ulReserved;
        public int ulRecipClass;
        public string lpszName;
        public string lpszAddress;
        public int ulEIDSize;
        public IntPtr lpEntryID;
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Ansi)]
    public struct MapiFileDesc
    {
        public int ulReserved;
        public int flFlags;
        public int nPosition;
        public string lpszPathName;
        public string lpszFileName;
        public IntPtr lpFileType;
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Ansi)]
    public struct MapiMessage
    {
        public int ulReserved;
        public string lpszSubject;
        public string lpszNoteText;
        public string lpszMessageType;
        public string lpszDateReceived;
        public string lpszConversationID;
        public int flFlags;
        public IntPtr lpOriginator;
        public int nRecipCount;
        public IntPtr lpRecips;
        public int nFileCount;
        public IntPtr lpFiles;
    }

    [DllImport("MAPI32.DLL", CharSet = CharSet.Ansi)]
    public static extern int MAPISendMail(
        IntPtr lhSession,
        IntPtr ulUIParam,
        ref MapiMessage lpMessage,
        int flFlags,
        int ulReserved);
}
'@

if (-not ('NativeMapi' -as [type])) {
    Add-Type -TypeDefinition $code
}

$recipient = New-Object NativeMapi+MapiRecipDesc
$recipient.ulRecipClass = 1
$recipient.lpszName = $To
$recipient.lpszAddress = "SMTP:$To"

$fileDesc = New-Object NativeMapi+MapiFileDesc
$fileDesc.nPosition = -1
$fileDesc.lpszPathName = $AttachmentPath
$fileDesc.lpszFileName = [System.IO.Path]::GetFileName($AttachmentPath)

$recipSize = [Runtime.InteropServices.Marshal]::SizeOf([type][NativeMapi+MapiRecipDesc])
$fileSize = [Runtime.InteropServices.Marshal]::SizeOf([type][NativeMapi+MapiFileDesc])
$recipPtr = [Runtime.InteropServices.Marshal]::AllocHGlobal($recipSize)
$filePtr = [Runtime.InteropServices.Marshal]::AllocHGlobal($fileSize)

try {
    [Runtime.InteropServices.Marshal]::StructureToPtr($recipient, $recipPtr, $false)
    [Runtime.InteropServices.Marshal]::StructureToPtr($fileDesc, $filePtr, $false)

    $message = New-Object NativeMapi+MapiMessage
    $message.lpszSubject = $Subject
    $message.lpszNoteText = $Body
    $message.nRecipCount = 1
    $message.lpRecips = $recipPtr
    $message.nFileCount = 1
    $message.lpFiles = $filePtr

    $MAPI_LOGON_UI = 0x00000001
    $MAPI_DIALOG = 0x00000008
    $flags = $MAPI_LOGON_UI -bor $MAPI_DIALOG

    $result = [NativeMapi]::MAPISendMail([IntPtr]::Zero, [IntPtr]::Zero, [ref]$message, $flags, 0)
    Write-Output "MAPI_RESULT=$result"
}
finally {
    [Runtime.InteropServices.Marshal]::FreeHGlobal($recipPtr)
    [Runtime.InteropServices.Marshal]::FreeHGlobal($filePtr)
}
