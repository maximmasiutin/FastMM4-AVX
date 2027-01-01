program BorlndMMLeakWrapperTest;

// Regression test for the two expected-leak routines of the replacement
// BorlndMM units for C++ Builder. RegisterExpectedMemoryLeak and
// UnregisterExpectedMemoryLeak of those units have the same names as the
// routines of FastMM4 that they forward to, and the call inside each was not
// qualified with the unit name, so each routine called itself until the stack
// ran out. That happened in the default build, where memory leak reporting
// is enabled.
//
// The check calls both routines of the CB2007 unit. Before the fix the
// program ended in a stack overflow at the first call, so reaching the last
// line is the first verdict; the results are then compared with what FastMM4
// answers for a pointer that is registered once and unregistered twice.
//
// The unit includes FastMM4Options.inc, so the compiler has to be given the
// directory of that file as an include path:
//
//   dcc32 -B -CC -I..\.. BorlndMMLeakWrapperTest.dpr
//
// In a build without memory leak reporting both routines answer False, which
// the program also checks.

{$APPTYPE CONSOLE}

{$Include FastMM4Options.inc}

uses
  FastMM4 in '..\..\FastMM4.pas',
  FastMM4Messages in '..\..\FastMM4Messages.pas',
  BorlndMM in '..\..\Replacement BorlndMM DLL\CB2007\BorlndMM.pas';

const
  TEST_PASSED = 0;
  TEST_FAILED = 1;

var
  GFailed: Boolean;

procedure Check(ACondition: Boolean; const AName: string);
begin
  if ACondition then
    WriteLn('  ok    ', AName)
  else
  begin
    WriteLn('  FAIL  ', AName);
    GFailed := True;
  end;
  Flush(Output);
end;

var
  LBlock: Pointer;
  LFirst, LSecond, LThird: Boolean;
begin
  GFailed := False;
  WriteLn('expected-leak routines of the replacement BorlndMM unit');
  Flush(Output);
  LBlock := BorlndMM.SysGetMem(16);
  Check(LBlock <> nil, 'SysGetMem returns a block');
  LFirst := BorlndMM.RegisterExpectedMemoryLeak(LBlock);
  WriteLn('  ok    RegisterExpectedMemoryLeak returns');
  Flush(Output);
  LSecond := BorlndMM.UnregisterExpectedMemoryLeak(LBlock);
  WriteLn('  ok    UnregisterExpectedMemoryLeak returns');
  Flush(Output);
  LThird := BorlndMM.UnregisterExpectedMemoryLeak(LBlock);
{$ifdef EnableMemoryLeakReporting}
  Check(LFirst, 'the pointer is registered');
  Check(LSecond, 'the pointer is unregistered');
  Check(not LThird, 'a pointer that is not registered is refused');
{$else}
  Check(not LFirst, 'registering answers False without leak reporting');
  Check(not LSecond, 'unregistering answers False without leak reporting');
  Check(not LThird, 'unregistering again answers False');
{$endif}
  Check(BorlndMM.SysFreeMem(LBlock) = 0, 'SysFreeMem releases the block');
  if GFailed then
  begin
    WriteLn('FAILED');
    ExitCode := TEST_FAILED;
  end
  else
  begin
    WriteLn('all checks passed');
    ExitCode := TEST_PASSED;
  end;
end.
