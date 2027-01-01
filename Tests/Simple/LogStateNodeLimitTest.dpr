program LogStateNodeLimitTest;

// Regression test for the node limit of LogMemoryManagerStateToFile. The
// routine keeps one tree node per class in an array of MaxMemoryLogNodes
// (100000) entries and added a node for every new class without comparing the
// node count with that limit, so a program holding instances of more classes
// than that made the routine write past its work area.
//
// The check builds 110000 records that pass the class detection of the
// routine (a self pointer, no parent and a class name), allocates one small
// block per record with the record address in its first field, and calls the
// routine. The call has to return True. Class detection exists on Delphi for
// Windows only, so on every other target each block counts as an unknown type
// and the check passes with or without the limit.
//
//   dcc32 -B LogStateNodeLimitTest.dpr
//   fpc -B -Mdelphi -Twin32 -Pi386 LogStateNodeLimitTest.dpr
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
  CClassCount = 110000;
  {The room one record takes, and the place of the class pointer inside it.
   The fields the routine reads all lie below the class pointer.}
  CSlotSize = 256;
  CClassOffset = 224;
  CStateFileName = 'LogStateNodeLimitTest_state.txt';
  CClassName: string[8] = 'FakeType';

type
  PPointerSlot = ^Pointer;
  TBlockList = array[0..CClassCount - 1] of Pointer;
  PBlockList = ^TBlockList;

var
  LArea, LClass: PAnsiChar;
  LBlocks: PBlockList;
  LIndex: Integer;
  LLogged: Boolean;
  LStateFile: file;

begin
  WriteLn('node limit of LogMemoryManagerStateToFile');
  GetMem(LArea, CClassCount * CSlotSize);
  FillChar(LArea^, CClassCount * CSlotSize, 0);
  GetMem(LBlocks, SizeOf(TBlockList));
  for LIndex := 0 to CClassCount - 1 do
  begin
    LClass := LArea + LIndex * CSlotSize + CClassOffset;
{$IFNDEF FPC}
    {The parent class and the type information stay nil.}
    PPointerSlot(LClass + vmtSelfPtr)^ := LClass;
    PPointerSlot(LClass + vmtClassName)^ := @CClassName;
{$ENDIF}
    GetMem(LBlocks^[LIndex], SizeOf(Pointer));
    PPointerSlot(LBlocks^[LIndex])^ := LClass;
  end;
  {The routine does not replace an existing file on every target, so a state
   file left by an earlier run is removed first.}
  Assign(LStateFile, CStateFileName);
  {$I-}
  Erase(LStateFile);
  {$I+}
  LIndex := IOResult;
  LLogged := LogMemoryManagerStateToFile(CStateFileName, '');
  for LIndex := 0 to CClassCount - 1 do
    FreeMem(LBlocks^[LIndex]);
  FreeMem(LBlocks);
  FreeMem(LArea);
  if not LLogged then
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
