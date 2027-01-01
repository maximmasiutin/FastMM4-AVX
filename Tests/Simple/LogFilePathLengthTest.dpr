program LogFilePathLengthTest;

// Regression test for the length of the FastMMLogFilePath environment
// variable. SetDefaultMMLogFileName reads the variable into a buffer on its
// stack and appends the log file name to it. It used the value the read
// returned as an index without checking it, and a read that does not fit
// returns the size it needs instead of the length it stored, so a long value
// moved the write past the end of the buffer and over the frame of the caller.
// A value that did fit could still leave no room for the file name.
//
// The check sets the variable to one length after another and asks for the
// default log file name each time through SetMMLogFileName, which is the
// public route to the routine. Before the fix the program did not survive the
// lengths near and above the buffer size, so reaching the last line is the
// verdict; nothing is read back, because the name is not exported.
//
// The routine exists only in a build that writes an event log, so the program
// has to be built with one of the options that ask for it:
//
//   fpc -B -Mdelphi -Twin32 -Pi386 -Fu../.. -dFullDebugMode -dLoadDebugDLLDynamically LogFilePathLengthTest.dpr
//
// In any other build it reports that it skipped, with a passing exit code.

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
  CMaxLength = 32000;

{$IFDEF FullDebugMode}
var
  {Static, so that the test itself puts nothing of this size on the stack.}
  GValue: array[0..CMaxLength] of AnsiChar;

procedure TryLength(ALength: Integer);
var
  LIndex: Integer;
begin
  GValue[0] := 'C';
  GValue[1] := ':';
  GValue[2] := '\';
  for LIndex := 3 to ALength - 1 do
    GValue[LIndex] := 'a';
  GValue[ALength] := #0;
  SetEnvironmentVariableA('FastMMLogFilePath', @GValue[0]);
  {nil asks for the default name, which reads the variable again.}
  SetMMLogFileName(nil);
end;

procedure TryRange(AFrom, ATo: Integer);
var
  LLength: Integer;
begin
  for LLength := AFrom to ATo do
    TryLength(LLength);
  WriteLn('  ok    lengths ', AFrom, ' to ', ATo);
  Flush(Output);
end;
{$ENDIF}

begin
{$IFDEF FullDebugMode}
  WriteLn('the default log file name across lengths of FastMMLogFilePath');
  Flush(Output);
  {Around the size of the log file name buffer, where the file name stops
   fitting.}
  TryRange(4, 64);
  TryRange(900, 1100);
  {Around the size of the buffer the variable is read into.}
  TryRange(1950, 2150);
  {Well past both, up to what an environment variable can hold.}
  TryRange(4000, 4010);
  TryRange(CMaxLength - 10, CMaxLength);
  SetEnvironmentVariableA('FastMMLogFilePath', nil);
  SetMMLogFileName(nil);
  WriteLn('all checks passed');
{$ELSE}
  WriteLn('skipped: the log file name exists only in a build with FullDebugMode');
{$ENDIF}
  ExitCode := TEST_PASSED;
end.
