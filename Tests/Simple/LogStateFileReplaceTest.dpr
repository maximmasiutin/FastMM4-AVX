program LogStateFileReplaceTest;

// Regression test for LogMemoryManagerStateToFile over a file that already
// exists. On Windows the routine replaces the file. On the POSIX targets it
// created the file with O_EXCL and did nothing else, so the second call with
// one name returned False and left the old file in place.
//
// The check writes a file of its own under the state file name, calls the
// routine twice and reads the first line back. Both calls have to return True
// and the line written first has to be gone.
//
//   fpc -B -Mdelphi -Tlinux -Px86_64 LogStateFileReplaceTest.dpr
//
// The state file is written to the current directory and left there.

{$IFNDEF UNIX}
{$APPTYPE CONSOLE}
{$ENDIF}

uses
  FastMM4 in '..\..\FastMM4.pas',
  FastMM4Messages in '..\..\FastMM4Messages.pas';

const
  TEST_PASSED = 0;
  TEST_FAILED = 1;
  CStateFileName = 'LogStateFileReplaceTest_state.txt';
  CMarker = 'line of the file that was there before';

var
  LFile: Text;
  {A short string, so that the test itself allocates nothing.}
  LLine: ShortString;
  LPass: Integer;

begin
  WriteLn('LogMemoryManagerStateToFile over an existing file');
  ExitCode := TEST_PASSED;
  Assign(LFile, CStateFileName);
  Rewrite(LFile);
  WriteLn(LFile, CMarker);
  Close(LFile);
  for LPass := 1 to 2 do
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
    WriteLn('  FAIL  the earlier file was not replaced');
    ExitCode := TEST_FAILED;
  end
  else
    WriteLn('  ok    the earlier file was replaced');
  if ExitCode = TEST_PASSED then
    WriteLn('all checks passed');
end.
