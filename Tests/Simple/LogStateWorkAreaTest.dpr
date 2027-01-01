program LogStateWorkAreaTest;

// Regression test for the work area of LogMemoryManagerStateToFile. The
// routine builds a tree of classes in a work area of about 4 MB and relied on
// the system to hand that area over zeroed, so that the node count starts at
// zero and every child pointer starts as nil. On Linux the area comes from
// valloc, which returns reused heap memory as it is, so the routine read its
// node count and its pointers from the content of a block freed earlier,
// followed those pointers and wrote through them.
//
// The check frees one big block first, which makes glibc serve the later
// blocks from its heap rather than from fresh pages. It then fills a block
// with the address of a variable that nothing else writes, frees the block
// and calls the routine. The variable has to stay zero. On a target whose
// system zero fills the work area the check passes with or without the fix.
//
//   fpc -B -Mdelphi -Tlinux -Px86_64 LogStateWorkAreaTest.dpr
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
  CBlockSize = 8 * 1024 * 1024;
  CStateFileName = 'LogStateWorkAreaTest_state.txt';

type
  PPointerSlot = ^Pointer;
  {An unsigned integer of the size of a pointer, under a name every supported
   compiler can be given.}
{$IFDEF FPC}
  TAddress = PtrUInt;
{$ELSE}
  {$IFDEF CPUX64}
  TAddress = NativeUInt;
  {$ELSE}
  TAddress = Cardinal;
  {$ENDIF}
{$ENDIF}

var
  {Stands in for a tree node: two child pointers, a class pointer and two
   counters, with room to spare.}
  GVictim: array[0..7] of Pointer;
  LBig, LBlock, LGuard, LFront: Pointer;
  LSlot: PAnsiChar;
  LOffset, LIndex: Integer;
  LChanged, LLogged: Boolean;
  LStateFile: file;

begin
  WriteLn('work area of LogMemoryManagerStateToFile');
  for LIndex := 0 to 7 do
    GVictim[LIndex] := nil;
  GetMem(LBig, 2 * CBlockSize);
  FreeMem(LBig);
  GetMem(LBlock, CBlockSize);
  {A second block behind the first keeps the heap from being trimmed.}
  GetMem(LGuard, 64 * 1024);
  {Every slot holds the address of the variable. The first slot of each page
   is zero, so that a node count read from the block is zero.}
  LSlot := PAnsiChar(LBlock);
  LOffset := 0;
  while LOffset <= CBlockSize - SizeOf(Pointer) do
  begin
    if (TAddress(LSlot + LOffset) and 4095) = 0 then
      PPointerSlot(LSlot + LOffset)^ := nil
    else
      PPointerSlot(LSlot + LOffset)^ := @GVictim;
    Inc(LOffset, SizeOf(Pointer));
  end;
  FreeMem(LBlock);
  {A later allocation takes the front of the freed block.}
  GetMem(LFront, 512 * 1024);
  {The routine does not replace an existing file on every target, so a state
   file left by an earlier run is removed first.}
  Assign(LStateFile, CStateFileName);
  {$I-}
  Erase(LStateFile);
  {$I+}
  LIndex := IOResult;
  LLogged := LogMemoryManagerStateToFile(CStateFileName, '');
  LChanged := False;
  for LIndex := 0 to 7 do
    if GVictim[LIndex] <> nil then
      LChanged := True;
  FreeMem(LFront);
  FreeMem(LGuard);
  if LChanged then
  begin
    WriteLn('  FAIL  a variable outside the work area was written');
    ExitCode := TEST_FAILED;
  end
  else if not LLogged then
  begin
    WriteLn('  FAIL  the state could not be logged');
    ExitCode := TEST_FAILED;
  end
  else
  begin
    WriteLn('all checks passed');
    ExitCode := TEST_PASSED;
  end;
end.
