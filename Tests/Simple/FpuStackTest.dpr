program FpuStackTest;

// Regression test for the FPU stack corruption fixed in the 32-bit fixed size
// move routines Move36, Move44, Move52, Move60 and Move68 (pleriche/FastMM4
// issue 85). Those routines copied through the x87 stack with fild and fistp.
// A caller that already held values there overflowed the eight register stack,
// which corrupts the caller's values and raises an invalid operation, and the
// fix replaced the sequence with rep movsd, which touches no floating point
// state at all. See https://stackoverflow.com/q/79833922/6910868
//
// What this checks is the property the fix restored: an upsize of a small
// block leaves the x87 stack exactly as it found it. The check is written
// against the allocator rather than against the routines, because they are
// internal to the unit and cannot be called from a test program.
//
// Which routine the check reaches depends on the build, and only one of the
// two builds guards the fix:
//
//   fpc -B -Mdelphi -Twin32 -Pi386 -Fu../.. -dDisable32BitSSE FpuStackTest.dpr
//     installs the repaired Move36 to Move68, so reverting the fix makes this
//     program fail. This is the build that protects the fix, and the one to
//     run in continuous integration.
//
//   fpc -B -Mdelphi -Twin32 -Pi386 -Fu../.. FpuStackTest.dpr
//     installs Move36_32BIT_SSE to Move68_32BIT_SSE instead on any host whose
//     CPU has SSE, which is every current one. Those are separate routines
//     that never used the x87 stack, so this build passes whether or not the
//     fix is present. It is worth running as a check of the SSE family, but it
//     is not a regression test for issue 85.
//
// A second check covers the 32-bit FastAllocMem, whose zero fill for a CPU
// without ERMS also went through the x87 stack, with fldz and fst. With all
// eight registers occupied fldz faults, and the loop then stored the x87
// indefinite value instead of zero, so AllocMem returned a block that was not
// zero filled. The fix zeroes through a general purpose register. The check
// fills the x87 stack before each call and requires every block to come back
// zeroed with the x87 state untouched. The build that guards this fix is
//
//   fpc -B -Mdelphi -Twin32 -Pi386 -Fu../.. -dDisableERMS FpuStackTest.dpr
//     takes the ERMS path out of the unit, so the repaired loop runs on every
//     CPU. In the other two builds a CPU with ERMS zeroes with rep stosb, and
//     the AllocMem check passes whether or not the fix is present. The same
//     build guards the variable size move routines MoveX16LP and MoveX8LP.
//     Without ERMS they copied through MMX while EnableMMX was the default in
//     FastMM4Options.inc, and the emms that ends that path empties the x87
//     stack. The upsize check reaches MoveX16LP and the downsize check reaches
//     MoveX8LP, so each of them fails in this build if the default returns.
//
// On a 64-bit target the routines under test do not exist and the program
// reports that it skipped, with a passing exit code.

{$IFDEF FPC}
  {$MODE DELPHI}
  {$ASMMODE INTEL}
{$ENDIF}
{$APPTYPE CONSOLE}

uses
  FastMM4 in '..\..\FastMM4.pas',
  FastMM4Messages in '..\..\FastMM4Messages.pas';

const
  TEST_PASSED = 0;
  TEST_FAILED = 1;

type
  {Declared here rather than taken from SysUtils, which this program otherwise
   has no use for. The bound is the one both Delphi and FreePascal use for this
   type, and only the first CHighSize bytes are ever touched.}
  TByteArray = array[0..32767] of Byte;
  PByteArray = ^TByteArray;

var
  GFailures: Integer = 0;

procedure Say(const AText: string);
begin
  WriteLn(AText);
  Flush(Output);
end;

{Integer to text through Str into a ShortString the caller owns. This is here
 rather than IntToStr so the program needs nothing from SysUtils: a test of the
 allocator is better off not pulling in a unit it does not otherwise use.}
procedure IntToShortStr(AValue: Integer; var AText: ShortString);
begin
  Str(AValue, AText);
end;

procedure SayValue(const APrefix: ShortString; AValue: Integer);
var
  LDigits: ShortString;
begin
  IntToShortStr(AValue, LDigits);
  WriteLn(APrefix, LDigits);
  Flush(Output);
end;

procedure Check(ACondition: Boolean; const AWhat: string);
begin
  if ACondition then
    Say('  ok    ' + AWhat)
  else
  begin
    Say('  FAIL  ' + AWhat);
    Inc(GFailures);
  end;
end;

{$IFDEF CPU386}

{word ptr is spelled out on both, because Delphi's inline assembler wants the
 operand size and will not infer it from the instruction.}
function FpuControlWord: Word; assembler;
asm
  push  eax
  fnstcw word ptr [esp]
  pop   eax
end;

procedure FpuSetControlWord(AValue: Word); assembler;
asm
  push  eax
  fldcw word ptr [esp]
  pop   eax
end;

{Seven values on the x87 stack leave one register free, which is the state that
 made the old sequence overflow: it pushed before it popped.}
procedure FpuInitAndPushSeven; assembler;
asm
  fninit
  fldz
  fldz
  fldz
  fldz
  fldz
  fldz
  fldz
end;

function FpuStatusWord: Word; assembler;
asm
  fstsw ax
end;

{The tag word says which of the eight registers hold a value, two bits each,
 which the stack pointer alone does not: a routine that resets the x87 state
 leaves the pointer at zero and every register empty. fnstenv writes the 28
 byte protected mode environment, with the tag word at offset 8, and masks
 every exception as it does so, so the control word it saved is loaded back.}
function FpuTagWord: Word; assembler;
asm
  sub   esp, 28
  fnstenv [esp]
  fldcw word ptr [esp]
  movzx eax, word ptr [esp + 8]
  add   esp, 28
end;

procedure FpuReset; assembler;
asm
  fninit
end;

{Upsize a small block of every size that the fixed size movers serve, with the
 x87 stack loaded, and then ask the status word what happened to it.}
procedure TestFpuStackAcrossUpsize;
const
  CLowSize = 33;
  CHighSize = 96;
var
  LBlock: Pointer;
  {PByteArray rather than PByte, because indexing a PByte needs POINTERMATH,
   which arrived in Delphi 2009 and this unit still compiles on Delphi 4.}
  LBytes: PByteArray;
  LSize, LIndex: Integer;
  LDataKept: Boolean;
  LBefore, LAfter, LTagBefore, LTagAfter: Word;
  LTopBefore, LTopAfter: Integer;
  {fninit resets the control word as well as the stack, so the value the
   runtime set up is saved here and put back in the finally below, which is
   what makes the restore happen even when an allocation raises.}
  LSavedControlWord: Word;
  LUpsizeCount: ShortString;
begin
  Say('the x87 stack across a small block upsize');
  LDataKept := True;
  LTagAfter := 0;
  LAfter := 0;
  LSavedControlWord := FpuControlWord;

  FpuInitAndPushSeven;
  LBefore := FpuStatusWord;
  LTagBefore := FpuTagWord;

  try
    for LSize := CLowSize to CHighSize do
    begin
      {The procedure form of GetMem, which is the only one Delphi has: the
       function form exists in FreePascal alone.}
      GetMem(LBlock, LSize);
      try
        LBytes := LBlock;
        for LIndex := 0 to LSize - 1 do
          LBytes^[LIndex] := Byte((LIndex + LSize) and $FF);
        {A grow of this size cannot stay in place, so the allocator copies the
         old contents with the fixed size move procedure of the old block type.}
        ReallocMem(LBlock, LSize + 256);
        LBytes := LBlock;
        for LIndex := 0 to LSize - 1 do
          if LBytes^[LIndex] <> Byte((LIndex + LSize) and $FF) then
            LDataKept := False;
      finally
        {ReallocMem can raise after GetMem has succeeded, and a block left live
         at that point would be reported at shutdown as a leak of this test,
         which is exactly the noise that would hide the real failure.}
        FreeMem(LBlock);
      end;
    end;
    LTagAfter := FpuTagWord;
    LAfter := FpuStatusWord;
  finally
    {GetMem and ReallocMem can raise, and the x87 stack and control word are
     both loaded at this point, so leaving either as the test set it would
     follow the exception into the handler and out through shutdown.}
    FpuReset;
    FpuSetControlWord(LSavedControlWord);
  end;

  LTopBefore := (LBefore shr 11) and 7;
  LTopAfter := (LAfter shr 11) and 7;

  Check(LTopBefore = 1, 'seven values loaded, so the stack pointer reads one');
  IntToShortStr(CHighSize - CLowSize + 1, LUpsizeCount);
  Check(LTopAfter = LTopBefore, 'the stack pointer is where it was after '
    + LUpsizeCount + ' upsizes');
  {A mover that went through MMX and ended with emms leaves every register
   empty, which the tag word shows whatever the pointer reads.}
  Check(LTagAfter = LTagBefore, 'all seven registers still hold their values');
  Check((LAfter and $0040) = 0, 'no stack fault is flagged');
  Check((LAfter and $0001) = 0, 'no invalid operation is flagged');
  Check(LDataKept, 'every upsized block kept its contents');
  Check(FpuControlWord = LSavedControlWord, 'the control word is back as the runtime set it');
end;

{Downsize a small block far enough that the allocator moves it, with the x87
 stack loaded. A small block is moved on a downsize only when the new size is
 under a quarter of what the block holds, and that copy goes through the
 variable size mover of the build's alignment, MoveX8LP by default, which the
 upsize check never reaches.}
procedure TestFpuStackAcrossDownsize;
const
  COldSize = 2000;
  CLowSize = 9;
  CHighSize = 96;
var
  LBlock, LOldBlock: Pointer;
  LBytes: PByteArray;
  LSize, LIndex, LNotMoved: Integer;
  LDataKept: Boolean;
  LBefore, LAfter, LTagBefore, LTagAfter: Word;
  LTopBefore, LTopAfter: Integer;
  LSavedControlWord: Word;
  LDownsizeCount: ShortString;
begin
  Say('the x87 stack across a small block downsize that moves the block');
  LDataKept := True;
  LNotMoved := 0;
  LTagAfter := 0;
  LAfter := 0;
  LSavedControlWord := FpuControlWord;

  FpuInitAndPushSeven;
  LBefore := FpuStatusWord;
  LTagBefore := FpuTagWord;

  try
    for LSize := CLowSize to CHighSize do
    begin
      GetMem(LBlock, COldSize);
      try
        LBytes := LBlock;
        for LIndex := 0 to LSize - 1 do
          LBytes^[LIndex] := Byte((LIndex + LSize) and $FF);
        LOldBlock := LBlock;
        ReallocMem(LBlock, LSize);
        {A downsize that stayed in place copied nothing, so it is counted and
         reported: the check would otherwise pass without reaching the mover.}
        if LBlock = LOldBlock then
          Inc(LNotMoved);
        LBytes := LBlock;
        for LIndex := 0 to LSize - 1 do
          if LBytes^[LIndex] <> Byte((LIndex + LSize) and $FF) then
            LDataKept := False;
      finally
        FreeMem(LBlock);
      end;
    end;
    LTagAfter := FpuTagWord;
    LAfter := FpuStatusWord;
  finally
    FpuReset;
    FpuSetControlWord(LSavedControlWord);
  end;

  LTopBefore := (LBefore shr 11) and 7;
  LTopAfter := (LAfter shr 11) and 7;

  Check(LTopBefore = 1, 'seven values loaded, so the stack pointer reads one');
  Check(LNotMoved = 0, 'every downsize moved the block');
  IntToShortStr(CHighSize - CLowSize + 1, LDownsizeCount);
  Check(LTopAfter = LTopBefore, 'the stack pointer is where it was after '
    + LDownsizeCount + ' downsizes');
  Check(LTagAfter = LTagBefore, 'all seven registers still hold their values');
  Check((LAfter and $0040) = 0, 'no stack fault is flagged');
  Check((LAfter and $0001) = 0, 'no invalid operation is flagged');
  Check(LDataKept, 'every downsized block kept its contents');
  Check(FpuControlWord = LSavedControlWord, 'the control word is back as the runtime set it');
end;

{All eight registers in use, which is the state in which a load cannot succeed:
 the processor flags a stack fault and leaves the indefinite value on top.}
procedure FpuInitAndPushEight; assembler;
asm
  fninit
  fldz
  fldz
  fldz
  fldz
  fldz
  fldz
  fldz
  fldz
end;

{AllocMem has to return zeroed memory whatever the caller holds on the x87
 stack. The 32-bit assembly FastAllocMem used to zero small and medium blocks by
 loading zero with fldz and storing it eight bytes at a time. With all eight
 registers occupied the load failed, the stores wrote the indefinite value
 rather than zero, and the caller received memory that was not zero filled, with
 a stack fault flagged. That path is the one taken when the CPU has no ERMS or
 the unit is built with DisableERMS; the fix zeroes through a general register.
 Every block is dirtied and freed first, so a block that is merely handed back
 unzeroed is caught as well. The stack is filled again before every call,
 because the old loop ended by freeing the register it had failed to load, which
 left room for the next load and hid every call after the first.}
procedure TestAllocMemZeroFillWithFullFpuStack;
const
  CLowSize = 1;
  CHighSize = 3000;
var
  LBlock: Pointer;
  LBytes: PByteArray;
  LSize, LIndex, LDirtyBlocks: Integer;
  LBefore, LAfter, LStatus, LTagBefore: Word;
  LTopBefore, LTopMoved, LTagChanged: Integer;
  LSavedControlWord: Word;
begin
  Say('AllocMem zero fill with all eight x87 registers in use');
  LDirtyBlocks := 0;
  LTopMoved := 0;
  LTagChanged := 0;
  LAfter := 0;
  LSavedControlWord := FpuControlWord;

  FpuInitAndPushEight;
  LBefore := FpuStatusWord;

  try
    for LSize := CLowSize to CHighSize do
    begin
      GetMem(LBlock, LSize);
      LBytes := LBlock;
      for LIndex := 0 to LSize - 1 do
        LBytes^[LIndex] := $FF;
      FreeMem(LBlock);

      {FastAllocMem is called by name. AllocMem lives in SysUtils on the old
       compilers, whose memory manager record has no AllocMem entry, so there
       it is a GetMem and a FillChar and never reaches the routine under test.}
      FpuInitAndPushEight;
      LTagBefore := FpuTagWord;
      LBlock := FastAllocMem(LSize);
      LStatus := FpuStatusWord;
      {A zero fill that emptied the stack first would leave the pointer at
       zero and no fault flagged, so the registers themselves are compared.}
      if FpuTagWord <> LTagBefore then
        Inc(LTagChanged);
      {The flags are sticky only until the next fninit, so they are collected
       call by call.}
      LAfter := LAfter or LStatus;
      if ((LStatus shr 11) and 7) <> 0 then
        Inc(LTopMoved);
      try
        LBytes := LBlock;
        for LIndex := 0 to LSize - 1 do
          if LBytes^[LIndex] <> 0 then
          begin
            Inc(LDirtyBlocks);
            Break;
          end;
      finally
        FreeMem(LBlock);
      end;
    end;
  finally
    FpuReset;
    FpuSetControlWord(LSavedControlWord);
  end;

  LTopBefore := (LBefore shr 11) and 7;

  Check(LTopBefore = 0, 'eight values loaded, so the stack pointer reads zero');
  Check(LDirtyBlocks = 0, 'every block from AllocMem is zero filled');
  if LDirtyBlocks <> 0 then
    SayValue('        blocks not zero filled: ', LDirtyBlocks);
  Check(LTopMoved = 0, 'the stack pointer is where it was after every call');
  Check(LTagChanged = 0, 'all eight registers still hold their values after every call');
  Check((LAfter and $0040) = 0, 'no stack fault is flagged');
  Check((LAfter and $0001) = 0, 'no invalid operation is flagged');
  Check(FpuControlWord = LSavedControlWord, 'the control word is back as the runtime set it');
end;

{$ENDIF CPU386}

{The exit code is set rather than the program halted. Halt abandons the frame it
 is called from, so any string the compiler built for these calls is still held
 when the allocator runs its leak check, and it is then reported as a leak of
 this program rather than of the runtime. Falling off the end of the main block
 finalises those temporaries first, which is what keeps the check clean.}
begin
{$IFDEF CPU386}
  {$IFDEF DisableERMS}
  {Without ERMS the upsize goes through the variable size move routines as
   well as the fixed size ones, and AllocMem zeroes through its own loop, so
   this build runs both checks on the paths a CPU without ERMS takes.}
  Say('FPU stack across the 32-bit move routines and the AllocMem zero fill');
  Say('built with DisableERMS, so the variable size movers and the AllocMem zero fill');
  Say('take the paths of a CPU without ERMS');
  TestFpuStackAcrossDownsize;
  TestFpuStackAcrossUpsize;
  TestAllocMemZeroFillWithFullFpuStack;
  {$ELSE}
  Say('FPU stack across the 32-bit fixed size move routines');
  {Disable32BitSSE is the switch this program is built with, not one FastMM4
   sets, so it is the one that can be read from here: 32BIT_SSE is defined
   inside the unit and is not visible in this scope.}
  {$IFDEF Disable32BitSSE}
  Say('built with the plain movers, which are the ones the fix repaired');
  {$ELSE}
  Say('note: built with the SSE movers, which never used the x87 stack, so this');
  Say('      run exercises them and does not guard the fix for issue 85;');
  Say('      build with -dDisable32BitSSE for the run that does');
  {$ENDIF}
  TestFpuStackAcrossUpsize;

  Say('note: built with ERMS enabled, so on a CPU that has it AllocMem zeroes with');
  Say('      rep stosb and this run does not guard the x87 zero fill fix;');
  Say('      build with -dDisableERMS for the run that does');
  TestAllocMemZeroFillWithFullFpuStack;
  {$ENDIF}

  if GFailures = 0 then
  begin
    Say('all checks passed');
    ExitCode := TEST_PASSED;
  end
  else
  begin
    SayValue('failures: ', GFailures);
    ExitCode := TEST_FAILED;
  end;
{$ELSE}
  Say('skipped: the move routines that used the x87 stack exist only in the 32-bit code path');
  ExitCode := TEST_PASSED;
{$ENDIF}
end.
