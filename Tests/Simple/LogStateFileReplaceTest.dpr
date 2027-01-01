program LogStateFileReplaceTest;

// Regression test for LogMemoryManagerStateToFile over a file that already
// exists. On Windows the routine replaces the file. On the POSIX targets it
// created the file with O_EXCL and did nothing else, so the second call with
// one name returned False and left the old file in place.
//
// The check runs twice. Each pass writes a file of its own under the state
// file name, calls the routine and reads the first line back. The call has to
// return True and the line written before it has to be gone. The second pass
// starts from the file the first call made.
//
// Under FreePascal on a Unix target the earlier file is also restricted to its
// owner, and the file that replaces it has to carry the same permission bits.
//
//   fpc -B -Mdelphi -Tlinux -Px86_64 LogStateFileReplaceTest.dpr
//
// The state file is written to the current directory and left there.

{$IFNDEF UNIX}
{$APPTYPE CONSOLE}
{$ENDIF}

{$IFDEF FPC}
  {$IFDEF UNIX}
    {$DEFINE CheckFileMode}
  {$ENDIF}
{$ENDIF}

uses
  {$IFDEF CheckFileMode}
  BaseUnix,
  {$ENDIF}
  FastMM4 in '..\..\FastMM4.pas',
  FastMM4Messages in '..\..\FastMM4Messages.pas';

const
  TEST_PASSED = 0;
  TEST_FAILED = 1;
  CStateFileName = 'LogStateFileReplaceTest_state.txt';
  CMarker = 'line of the file that was there before';
  {Read and write for the owner, nothing for anyone else.}
  COwnerOnly = $180;

var
  LFile: Text;
  {A short string, so that the test itself allocates nothing.}
  LLine: ShortString;
  LPass: Integer;
  {$IFDEF CheckFileMode}
  LStat: TStat;
  {$ENDIF}

begin
  WriteLn('LogMemoryManagerStateToFile over an existing file');
  ExitCode := TEST_PASSED;
  Assign(LFile, CStateFileName);
  for LPass := 1 to 2 do
  begin
    Rewrite(LFile);
    WriteLn(LFile, CMarker);
    Close(LFile);
    {$IFDEF CheckFileMode}
    if fpChmod(CStateFileName, COwnerOnly) <> 0 then
    begin
      WriteLn('  FAIL  call ', LPass, ' could not restrict the earlier file');
      ExitCode := TEST_FAILED;
    end;
    {$ENDIF}
    if LogMemoryManagerStateToFile(CStateFileName, '') then
      WriteLn('  ok    call ', LPass, ' logged the state')
    else
    begin
      WriteLn('  FAIL  call ', LPass, ' did not log the state');
      ExitCode := TEST_FAILED;
    end;
    LLine := '';
    Reset(LFile);
    if not Eof(LFile) then
      ReadLn(LFile, LLine);
    Close(LFile);
    if LLine = CMarker then
    begin
      WriteLn('  FAIL  call ', LPass, ' did not replace the earlier file');
      ExitCode := TEST_FAILED;
    end
    else
      WriteLn('  ok    call ', LPass, ' replaced the earlier file');
    {$IFDEF CheckFileMode}
    if (fpStat(CStateFileName, LStat) = 0) and ((LStat.st_mode and $1FF) = COwnerOnly) then
      WriteLn('  ok    call ', LPass, ' kept the permission bits of the earlier file')
    else
    begin
      WriteLn('  FAIL  call ', LPass, ' changed the permission bits of the earlier file');
      ExitCode := TEST_FAILED;
    end;
    {$ENDIF}
  end;
  if ExitCode = TEST_PASSED then
    WriteLn('all checks passed');
end.
