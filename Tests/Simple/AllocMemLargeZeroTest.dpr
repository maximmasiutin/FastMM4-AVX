program AllocMemLargeZeroTest;

// Regression test for the zero fill of a large block returned by AllocMem.
// FastAllocMem left a large block as the system handed it over, which is
// correct where the system returns fresh zeroed pages. On Linux a large block
// comes from valloc, which returns reused heap memory as it is, so a program
// received the content of a block it had freed earlier.
//
// The check frees one big block first, which makes glibc serve the later
// blocks from its heap rather than from fresh pages. For each size it then
// fills a block with a marker, allocates a second block behind it so that the
// heap is not trimmed, frees the first and asks FastAllocMem for the same
// size. Every byte of the result has to be zero. On a target whose system
// zero fills large blocks the check passes with or without the fix; build it
// with -dClearLargeBlocksInAllocMem there to run the clearing code itself.
//
//   fpc -B -Mdelphi -Tlinux -Px86_64 AllocMemLargeZeroTest.dpr
//
// FastAllocMem is called directly because the AllocMem of an old Delphi does
// its own fill and never reaches the memory manager. It is not exported in a
// FullDebugMode build, where the program reports that it skipped.

{$IFNDEF UNIX}
{$APPTYPE CONSOLE}
{$ENDIF}

uses
  FastMM4 in '..\..\FastMM4.pas',
  FastMM4Messages in '..\..\FastMM4Messages.pas';

const
  TEST_PASSED = 0;
  TEST_FAILED = 1;
  CMarker = $A5;

{$IFNDEF FullDebugMode}
var
  GFailures: Integer;

function FirstNonZero(ABlock: PAnsiChar; ASize: Integer): Integer;
var
  LIndex: Integer;
begin
  Result := -1;
  for LIndex := 0 to ASize - 1 do
    if ABlock[LIndex] <> #0 then
    begin
      Result := LIndex;
      Exit;
    end;
end;

procedure CheckSize(ASize: Integer);
var
  LFirst, LGuard, LZero: Pointer;
  LBad: Integer;
begin
  GetMem(LFirst, ASize);
  FillChar(LFirst^, ASize, CMarker);
  GetMem(LGuard, ASize);
  FreeMem(LFirst);
  LZero := FastAllocMem(ASize);
  if LZero = nil then
  begin
    WriteLn('  FAIL  size ', ASize, ': no block');
    Inc(GFailures);
  end
  else
  begin
    LBad := FirstNonZero(PAnsiChar(LZero), ASize);
    if LBad >= 0 then
    begin
      WriteLn('  FAIL  size ', ASize, ': byte ', LBad, ' is not zero');
      Inc(GFailures);
    end
    else if LZero = LFirst then
      WriteLn('  ok    size ', ASize, ' (the freed block was reused)')
    else
      WriteLn('  ok    size ', ASize);
    FastFreeMem(LZero);
  end;
  FreeMem(LGuard);
  Flush(Output);
end;

{A request for no bytes gets a block too, and the fill must not run for it:
 the size less one, which the assembly versions round, is negative then.}
procedure CheckZeroSize;
var
  LZero: Pointer;
begin
  LZero := FastAllocMem(0);
  if LZero <> nil then
    FastFreeMem(LZero);
  WriteLn('  ok    size 0');
  Flush(Output);
end;

var
  LBig: Pointer;
{$ENDIF}

begin
{$IFNDEF FullDebugMode}
  WriteLn('zero fill of large blocks returned by FastAllocMem');
  GFailures := 0;
  GetMem(LBig, 16 * 1024 * 1024);
  FreeMem(LBig);
  CheckZeroSize;
  {Small blocks, below and above one machine word.}
  CheckSize(1);
  CheckSize(9);
  {A medium block, which was always cleared.}
  CheckSize(200 * 1024);
  CheckSize(300 * 1024);
  CheckSize(1024 * 1024);
  {Sizes that are not a multiple of the word size.}
  CheckSize(1024 * 1024 + 1);
  CheckSize(1024 * 1024 + 5);
  CheckSize(1024 * 1024 + 7);
  CheckSize(4 * 1024 * 1024);
  if GFailures = 0 then
  begin
    WriteLn('all checks passed');
    ExitCode := TEST_PASSED;
  end
  else
  begin
    WriteLn(GFailures, ' check(s) failed');
    ExitCode := TEST_FAILED;
  end;
{$ELSE}
  WriteLn('skipped: FastAllocMem is not exported in a build with FullDebugMode');
  ExitCode := TEST_PASSED;
{$ENDIF}
end.
