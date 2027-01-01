program DebugLibraryWidePathTest;

// Regression test for the load of the debug support library from a module
// directory whose path does not survive the system code page. With
// RestrictDebugDLLLoadPath the library is loaded from the directory of the
// module and from nowhere else. The directory was found in a single byte
// string in the builds where a character is one byte, so a character outside
// the code page, or a double-byte character whose second byte is a backslash,
// gave a path that named another directory or none, and no library was
// loaded.
//
// Started without a parameter, the program creates a directory beside itself
// whose name holds the Katakana letter U+30BD, copies itself there under a
// name with the same letter, copies the debug support library beside the
// copy and runs the copy. The copy reports through its exit code whether the
// library was loaded. The letter is 83 5C in code page 932, and it is outside
// every single byte code page.
//
// The debug support library has to be beside the program:
//
//   fpc -B -Mdelphi -Twin32 -Pi386 -Fu../.. -dFullDebugMode -dLoadDebugDLLDynamically -dNoMessageBoxes DebugLibraryWidePathTest.dpr
//
// In a build without these options it reports that it skipped, with a passing
// exit code.

{$IFDEF FPC}
  {$MODE DELPHI}
{$ENDIF}
{$APPTYPE CONSOLE}

uses
  FastMM4 in '..\..\FastMM4.pas',
  FastMM4Messages in '..\..\FastMM4Messages.pas',
  Windows;

const
  TEST_PASSED = 0;
  TEST_FAILED = 1;

{$IFDEF FullDebugMode}{$IFDEF LoadDebugDLLDynamically}
  {$DEFINE HasDebugLibraryLoad}
{$ENDIF}{$ENDIF}

{$IFDEF HasDebugLibraryLoad}
const
  CBufferLength = 1024;
  CLetter = $30BD;
{$IFDEF WIN64}
  CLibraryName = 'FastMM_FullDebugMode64.dll';
{$ELSE}
  CLibraryName = 'FastMM_FullDebugMode.dll';
{$ENDIF}

type
  TWideBuffer = array[0..CBufferLength - 1] of WideChar;

{Declared here with untyped record parameters, because the compilers disagree
 on the record types the wide character form takes.}
function StartProcessW(AApplicationName, ACommandLine: PWideChar;
  AProcessAttributes, AThreadAttributes: Pointer; AInheritHandles: LongBool;
  ACreationFlags: Cardinal; AEnvironment: Pointer; ACurrentDirectory: PWideChar;
  AStartupInfo, AProcessInformation: Pointer): LongBool; stdcall;
  external 'kernel32.dll' name 'CreateProcessW';

var
  {Static buffers, so that the test itself allocates nothing and leaves no
   leak for the debug mode to report.}
  GDirectory, GNewDirectory, GSource, GTarget, GCommandLine: TWideBuffer;
  GDirectoryLength, GNewDirectoryLength, GLength: Integer;
  GStartupInfo: TStartupInfo;
  GProcessInformation: TProcessInformation;
  GExitCode: Cardinal;

procedure AppendText(var ABuffer: TWideBuffer; var ALength: Integer; const AText: ShortString);
var
  LIndex: Integer;
begin
  for LIndex := 1 to Length(AText) do
    if ALength < CBufferLength - 1 then
    begin
      ABuffer[ALength] := WideChar(Ord(AText[LIndex]));
      Inc(ALength);
    end;
  ABuffer[ALength] := WideChar(0);
end;

procedure AppendWide(var ABuffer: TWideBuffer; var ALength: Integer; const ASource: TWideBuffer; ASourceLength: Integer);
var
  LIndex: Integer;
begin
  for LIndex := 0 to ASourceLength - 1 do
    if ALength < CBufferLength - 1 then
    begin
      ABuffer[ALength] := ASource[LIndex];
      Inc(ALength);
    end;
  ABuffer[ALength] := WideChar(0);
end;

procedure AppendLetter(var ABuffer: TWideBuffer; var ALength: Integer);
begin
  if ALength < CBufferLength - 1 then
  begin
    ABuffer[ALength] := WideChar(CLetter);
    Inc(ALength);
  end;
  ABuffer[ALength] := WideChar(0);
end;

procedure Fail(const AText: ShortString);
begin
  WriteLn('  FAIL  ', AText);
  ExitCode := TEST_FAILED;
end;

procedure RunCopy;
var
  LTargetLength: Integer;
begin
  {The directory of this program, with its closing backslash.}
  GDirectoryLength := GetModuleFileNameW(0, @GDirectory[0], CBufferLength);
  if GDirectoryLength >= CBufferLength then
    GDirectoryLength := 0;
  while (GDirectoryLength > 0) and (GDirectory[GDirectoryLength - 1] <> '\') do
    Dec(GDirectoryLength);
  if GDirectoryLength = 0 then
  begin
    Fail('the path of the program could not be read');
    Exit;
  end;
  {The new directory.}
  GNewDirectoryLength := 0;
  AppendWide(GNewDirectory, GNewDirectoryLength, GDirectory, GDirectoryLength);
  AppendText(GNewDirectory, GNewDirectoryLength, 'WidePath');
  AppendLetter(GNewDirectory, GNewDirectoryLength);
  CreateDirectoryW(@GNewDirectory[0], nil);
  {The library.}
  GLength := 0;
  AppendWide(GSource, GLength, GDirectory, GDirectoryLength);
  AppendText(GSource, GLength, CLibraryName);
  LTargetLength := 0;
  AppendWide(GTarget, LTargetLength, GNewDirectory, GNewDirectoryLength);
  AppendText(GTarget, LTargetLength, '\' + CLibraryName);
  if not CopyFileW(@GSource[0], @GTarget[0], False) then
  begin
    Fail('the debug support library could not be copied; it has to be beside the program');
    Exit;
  end;
  {The program, under a name that holds the letter as well.}
  GLength := GetModuleFileNameW(0, @GSource[0], CBufferLength);
  LTargetLength := 0;
  AppendWide(GTarget, LTargetLength, GNewDirectory, GNewDirectoryLength);
  AppendText(GTarget, LTargetLength, '\Copy');
  AppendLetter(GTarget, LTargetLength);
  AppendText(GTarget, LTargetLength, '.exe');
  if not CopyFileW(@GSource[0], @GTarget[0], False) then
  begin
    Fail('the program could not be copied');
    Exit;
  end;
  GLength := 0;
  AppendText(GCommandLine, GLength, '"');
  AppendWide(GCommandLine, GLength, GTarget, LTargetLength);
  AppendText(GCommandLine, GLength, '" copy');
  FillChar(GStartupInfo, SizeOf(GStartupInfo), 0);
  GStartupInfo.cb := SizeOf(GStartupInfo);
  FillChar(GProcessInformation, SizeOf(GProcessInformation), 0);
  if not StartProcessW(@GTarget[0], @GCommandLine[0], nil, nil, False, 0, nil,
    nil, @GStartupInfo, @GProcessInformation) then
  begin
    Fail('the copy could not be started');
    Exit;
  end;
  WaitForSingleObject(GProcessInformation.hProcess, INFINITE);
  GExitCode := 2;
  GetExitCodeProcess(GProcessInformation.hProcess, GExitCode);
  CloseHandle(GProcessInformation.hThread);
  CloseHandle(GProcessInformation.hProcess);
  if GExitCode = TEST_PASSED then
    WriteLn('  ok    the copy loaded the library from its own directory')
  else
    Fail('the copy did not load the library from its own directory');
  {What was created is removed again, as far as the system allows.}
  DeleteFileW(@GTarget[0]);
  LTargetLength := 0;
  AppendWide(GTarget, LTargetLength, GNewDirectory, GNewDirectoryLength);
  AppendText(GTarget, LTargetLength, '\' + CLibraryName);
  DeleteFileW(@GTarget[0]);
  RemoveDirectoryW(@GNewDirectory[0]);
end;
{$ENDIF}

begin
{$IFDEF HasDebugLibraryLoad}
  if ParamCount > 0 then
  begin
    {The copy: the exit code is the whole report.}
    if FastMM_IsDebugSupportLibraryLoaded then
      ExitCode := TEST_PASSED
    else
      ExitCode := TEST_FAILED;
  end
  else
  begin
    WriteLn('the debug support library beside a module whose path is outside the code page');
    ExitCode := TEST_PASSED;
    if FastMM_IsDebugSupportLibraryLoaded then
    begin
      WriteLn('  ok    the program loaded the library from its own directory');
      RunCopy;
    end
    else
      Fail('the program did not load the library; it has to be beside the program');
    if ExitCode = TEST_PASSED then
      WriteLn('all checks passed');
  end;
{$ELSE}
  WriteLn('skipped: the build does not load the debug support library dynamically');
  ExitCode := TEST_PASSED;
{$ENDIF}
end.
