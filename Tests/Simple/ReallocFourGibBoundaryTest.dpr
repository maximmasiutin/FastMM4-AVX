program ReallocFourGibBoundaryTest;

// Regression test for the 64-bit assembly FastReallocMem, which tested only the
// low half of the pointer FastGetMem returned when a medium block had to move:
//
//   call FastGetMem
//   test eax, eax
//   jz @Done
//
// A block whose address is a multiple of 4 GiB has a zero low half, so the
// routine took a successful allocation for a failed one. It returned the new
// block without copying the old contents into it and without freeing the old
// block, so the caller lost its data and the old block leaked. The fix tests
// rax.
//
// The program has to make the allocator hand out such an address, and it does
// so by arranging the address space rather than by reaching into the unit:
//
//   1. It measures, in the first medium block pool, how far below the previous
//      block the moved block of a given upsize lands. Medium blocks are carved
//      from the top of a pool downwards, so that distance is the size of the
//      moved block.
//   2. It picks a multiple of 4 GiB with free address space on both sides and
//      reserves every free region below that window, so the window is the
//      lowest place the next medium block pool can go.
//   3. It uses up the first pool, which makes the allocator take the next pool
//      from the window, and then allocates filler blocks in the new pool until
//      the next block of the measured size lands exactly on the multiple.
//   4. It upsizes a block whose contents it knows, and checks that the result
//      is on the multiple and still holds those contents.
//
// The pointer can only be a multiple of 4 GiB when medium blocks are aligned
// to 16 bytes, so the test is built without 32 byte alignment. Only a 64-bit
// Delphi build reaches the assembly routine, so that is the build that guards
// the fix:
//
//   dcc64 -B -DDisableAVX;DisableAVX512 -NSWinapi;System ReallocFourGibBoundaryTest.dpr
//
// FreePascal compiles the Pascal FastReallocMem on 64-bit targets, which never
// had the defect, so this build passes with or without the fix and checks the
// same property of the Pascal routine:
//
//   fpc -B -Mdelphi -Twin64 -Px86_64 -Fu../.. -dDisableAVX -dDisableAVX512 ReallocFourGibBoundaryTest.dpr
//
// Step 2 depends on the operating system placing a new region at the lowest
// free address, which Windows does unless it is configured otherwise. When the
// block cannot be steered onto the multiple, the program says so and reports a
// skip with a passing exit code. Run with the argument "strict" to turn that
// skip into a failure, which is how continuous integration runs it, so that the
// test cannot stop testing without anyone noticing.
//
// On any target other than 64-bit Windows the program reports that it skipped.

{$IFDEF FPC}
  {$MODE DELPHI}
{$ENDIF}
{$APPTYPE CONSOLE}

uses
  FastMM4 in '..\..\FastMM4.pas',
  FastMM4Messages in '..\..\FastMM4Messages.pas'
  {$IFDEF WIN64}, Windows{$ENDIF};

const
  TEST_PASSED = 0;
  TEST_FAILED = 1;

procedure Say(const AText: string);
begin
  WriteLn(AText);
  Flush(Output);
end;

{$IFDEF WIN64}

const
  CFourGib = NativeUInt($100000000);
  {The window kept free for the new pool starts this far below the multiple. A
   medium block pool is larger than this, so a pool placed at the start of the
   window contains the multiple.}
  CWindowBelow = NativeUInt($100000);
  {How far the window extends above the multiple. It covers the largest pool
   size the unit is built with, so the pool always fits.}
  CWindowAbove = NativeUInt($200000);
  {The size of the block that is upsized, and of the ordinary filler blocks. A
   medium block in every build.}
  COldSize = 5160;
  {The size the block is upsized to. A medium block, and small enough that
   several filler blocks fit above it in the new pool.}
  CNewSize = 100000;
  {Used to exhaust most of the first pool quickly.}
  CBigFillSize = 100000;
  CFillByte = $5A;
  CMaxFill = 4096;
  CMaxReserved = 4096;
  CHighestMultiple = 16;

type
  TByteArray = array[0..32767] of Byte;
  PByteArray = ^TByteArray;

var
  GFill: array[0..CMaxFill - 1] of Pointer;
  GFillCount: Integer = 0;
  GReserved: array[0..CMaxReserved - 1] of Pointer;
  GReservedCount: Integer = 0;
  GStrict: Boolean = False;

procedure SayHex(const APrefix: string; AValue: NativeUInt);
const
  CDigits: array[0..15] of Char = '0123456789ABCDEF';
var
  LText: string;
  LIndex: Integer;
begin
  LText := '';
  for LIndex := 15 downto 0 do
    LText := LText + CDigits[(AValue shr (LIndex * 4)) and 15];
  Say(APrefix + '$' + LText);
end;

function PoolBase(APointer: Pointer): NativeUInt;
var
  LInfo: TMemoryBasicInformation;
begin
  Result := 0;
  if VirtualQuery(APointer, LInfo, SizeOf(LInfo)) <> 0 then
    Result := NativeUInt(LInfo.AllocationBase);
end;

function KeepBlock(ASize: Integer): Pointer;
begin
  GetMem(Result, ASize);
  if GFillCount < CMaxFill then
  begin
    GFill[GFillCount] := Result;
    Inc(GFillCount);
  end;
end;

{True when the whole of AStart to AEnd is free address space.}
function RangeIsFree(AStart, AEnd: NativeUInt): Boolean;
var
  LInfo: TMemoryBasicInformation;
  LRegionStart, LRegionEnd: NativeUInt;
begin
  Result := False;
  if VirtualQuery(Pointer(AStart), LInfo, SizeOf(LInfo)) = 0 then
    Exit;
  LRegionStart := NativeUInt(LInfo.BaseAddress);
  LRegionEnd := LRegionStart + NativeUInt(LInfo.RegionSize);
  Result := (LInfo.State = MEM_FREE) and (LRegionEnd >= AEnd);
end;

{Reserves every free region below ALimit, so that nothing can be placed there.
 Regions are reserved in 64K units, which is the granularity new regions are
 placed at, so a smaller remainder could not have held one anyway.}
procedure ReserveFreeSpaceBelow(ALimit: NativeUInt);
var
  LInfo: TMemoryBasicInformation;
  LAddress, LStart, LEnd: NativeUInt;
  LRegion: Pointer;
begin
  LAddress := $10000;
  while LAddress < ALimit do
  begin
    if VirtualQuery(Pointer(LAddress), LInfo, SizeOf(LInfo)) = 0 then
      Break;
    LStart := NativeUInt(LInfo.BaseAddress);
    LEnd := LStart + NativeUInt(LInfo.RegionSize);
    if LEnd <= LAddress then
      Break;
    LAddress := LEnd;
    if LInfo.State = MEM_FREE then
    begin
      if LEnd > ALimit then
        LEnd := ALimit;
      LStart := (LStart + $FFFF) and not NativeUInt($FFFF);
      LEnd := LEnd and not NativeUInt($FFFF);
      if LEnd > LStart then
      begin
        LRegion := VirtualAlloc(Pointer(LStart), LEnd - LStart, MEM_RESERVE, PAGE_NOACCESS);
        if (LRegion <> nil) and (GReservedCount < CMaxReserved) then
        begin
          GReserved[GReservedCount] := LRegion;
          Inc(GReservedCount);
        end;
      end;
    end;
  end;
end;

procedure ReleaseEverything;
var
  LIndex: Integer;
begin
  for LIndex := 0 to GFillCount - 1 do
    FreeMem(GFill[LIndex]);
  GFillCount := 0;
  for LIndex := 0 to GReservedCount - 1 do
    VirtualFree(GReserved[LIndex], 0, MEM_RELEASE);
  GReservedCount := 0;
end;

{Returns TEST_PASSED or TEST_FAILED. ASteered says whether the upsized block
 was placed on a multiple of 4 GiB, which is the only case that tests anything.}
function RunTest(var ASteered: Boolean): Integer;
var
  LMarker, LCalibration, LGuard, LOld, LLast: Pointer;
  LMovedSize, LFirstBase, LTarget, LWindow, LMultiple, LGap, LWanted: NativeUInt;
  LFillerSize, LLastSize: NativeUInt;
  LFillers, LIndex, LKept, LRun, LCalibrationIndex: Integer;
  LBytes: PByteArray;
begin
  Result := TEST_PASSED;
  ASteered := False;
  LOld := nil;
  try

  {Step 1. The allocator reuses a free block before it carves a new one, and
   the runtime's own start-up leaves some behind. Filler blocks are taken
   until three in a row sit directly below one another, which says the free
   blocks are used up and the pool is being carved from its bottom.}
  LGuard := nil;
  LLast := KeepBlock(COldSize);
  LFillerSize := 0;
  LRun := 0;
  LIndex := 0;
  while (LRun < 3) and (LIndex < 256) do
  begin
    LGuard := KeepBlock(COldSize);
    if (NativeUInt(LGuard) < NativeUInt(LLast))
      and (NativeUInt(LLast) - NativeUInt(LGuard) < 2 * COldSize)
      and ((LRun = 0) or (NativeUInt(LLast) - NativeUInt(LGuard) = LFillerSize)) then
    begin
      LFillerSize := NativeUInt(LLast) - NativeUInt(LGuard);
      Inc(LRun);
    end
    else
      LRun := 0;
    LLast := LGuard;
    Inc(LIndex);
  end;
  if LRun < 3 then
  begin
    Say('  consecutive blocks were not carved downwards');
    Exit;
  end;

  {Nothing is printed from here until the block under test is in place: the
   text is built in small blocks, and a new small block pool is itself a
   medium block, which would be carved between the blocks measured here.

   The calibration block has an allocated block directly above it, so its
   upsize cannot be satisfied in place and it has to move. The moved block is
   carved directly below the marker, so the distance between the two is the
   size of a moved block.}
  LCalibration := KeepBlock(COldSize);
  LCalibrationIndex := GFillCount - 1;
  LMarker := KeepBlock(COldSize);
  ReallocMem(LCalibration, CNewSize);
  GFill[LCalibrationIndex] := LCalibration;
  {The move freed the place the calibration block had; this block takes it.}
  KeepBlock(COldSize);
  {The block under test, directly below a block that stays allocated.}
  LGuard := KeepBlock(COldSize);
  LOld := KeepBlock(COldSize);
  Dec(GFillCount);

  if NativeUInt(LCalibration) >= NativeUInt(LMarker) then
  begin
    Say('  the calibration block did not land below its marker');
    Exit;
  end;
  LMovedSize := NativeUInt(LMarker) - NativeUInt(LCalibration);
  if (LMovedSize < CNewSize) or (LMovedSize > 2 * CNewSize) then
  begin
    Say('  the calibration distance is not a plausible block size');
    Exit;
  end;
  SayHex('  moved block size          ', LMovedSize);
  SayHex('  filler block size         ', LFillerSize);
  if (NativeUInt(LCalibration) - NativeUInt(LGuard) <> LFillerSize)
    or (NativeUInt(LGuard) - NativeUInt(LOld) <> LFillerSize) then
  begin
    Say('  the block under test is not directly below its guard');
    Exit;
  end;
  FillChar(LOld^, COldSize, CFillByte);
  LFirstBase := PoolBase(LOld);

    {Step 2.}
    LTarget := 0;
    for LMultiple := 1 to CHighestMultiple do
      if RangeIsFree(LMultiple * CFourGib - CWindowBelow, LMultiple * CFourGib + CWindowAbove) then
      begin
        LTarget := LMultiple * CFourGib;
        Break;
      end;
    if LTarget = 0 then
    begin
      Say('  no multiple of 4 GiB has free address space around it');
      Exit;
    end;
    LWindow := LTarget - CWindowBelow;
    SayHex('  target address            ', LTarget);
    ReserveFreeSpaceBelow(LWindow);

    {Step 3. Large steps while the first pool has room to spare, then filler
     sized steps until a block comes from another pool.}
    LLast := LGuard;
    while (PoolBase(LLast) = LFirstBase) and (NativeUInt(LLast) - LFirstBase > 3 * CBigFillSize)
      and (GFillCount < CMaxFill - 64) do
      LLast := KeepBlock(CBigFillSize);
    while (PoolBase(LLast) = LFirstBase) and (GFillCount < CMaxFill - 64) do
      LLast := KeepBlock(COldSize);
    if PoolBase(LLast) <> LWindow then
    begin
      SayHex('  the next pool was placed elsewhere, at ', PoolBase(LLast));
      Exit;
    end;

    {The moved block will sit LMovedSize below the last filler, so the last
     filler has to end up at LTarget + LMovedSize.}
    LWanted := LTarget + LMovedSize;
    if NativeUInt(LLast) <= LWanted then
    begin
      Say('  the first block of the new pool is already below the wanted address');
      Exit;
    end;
    LGap := NativeUInt(LLast) - LWanted;
    {Block sizes are a multiple of 256 plus a constant, so the gap is closed by
     some number of ordinary fillers followed by one filler that takes whatever
     is left. The right number is the one that leaves a remainder which is
     itself a block size, that is, congruent to an ordinary filler modulo 256,
     and small enough to stay a medium block.}
    LFillers := -1;
    for LIndex := 0 to 1023 do
      if (LGap >= NativeUInt(LIndex + 1) * LFillerSize)
        and (LGap - NativeUInt(LIndex) * LFillerSize <= 20 * LFillerSize)
        and (((LGap - NativeUInt(LIndex) * LFillerSize) and 255) = (LFillerSize and 255)) then
      begin
        LFillers := LIndex;
        Break;
      end;
    if LFillers < 0 then
    begin
      SayHex('  no run of filler blocks closes the gap of ', LGap);
      Exit;
    end;
    for LIndex := 1 to LFillers do
      LLast := KeepBlock(COldSize);
    LLastSize := LGap - NativeUInt(LFillers) * LFillerSize;
    LLast := KeepBlock(Integer(LLastSize - (LFillerSize - COldSize)));
    if NativeUInt(LLast) <> LWanted then
    begin
      SayHex('  the last filler missed the wanted address, it is at ', NativeUInt(LLast));
      Exit;
    end;

    {Step 4.}
    ReallocMem(LOld, CNewSize);
    SayHex('  upsized block address     ', NativeUInt(LOld));
    if NativeUInt(LOld) <> LTarget then
    begin
      Say('  the upsized block did not land on the target address');
      Exit;
    end;
    ASteered := True;

    LBytes := LOld;
    LKept := 0;
    for LIndex := 0 to COldSize - 1 do
      if LBytes^[LIndex] = CFillByte then
        Inc(LKept);
    if LKept = COldSize then
      Say('  ok    the block moved to a multiple of 4 GiB kept its contents')
    else
    begin
      Say('  FAIL  the block moved to a multiple of 4 GiB lost its contents');
      Result := TEST_FAILED;
    end;
  finally
    if LOld <> nil then
      FreeMem(LOld);
    ReleaseEverything;
  end;
end;

{$ENDIF WIN64}

{$IFDEF WIN64}
var
  LSteered: Boolean;
  LResult: Integer;
{$ENDIF}

{The exit code is set rather than the program halted, so that every temporary
 is finalised before the allocator runs its leak check.}
begin
{$IFDEF WIN64}
  Say('ReallocMem of a medium block that moves to a multiple of 4 GiB');
  GStrict := (ParamCount > 0) and (ParamStr(1) = 'strict');
  LResult := RunTest(LSteered);
  if LResult <> TEST_PASSED then
    ExitCode := TEST_FAILED
  else if LSteered then
  begin
    Say('all checks passed');
    ExitCode := TEST_PASSED;
  end
  else if GStrict then
  begin
    Say('FAIL  the block could not be steered onto a multiple of 4 GiB, and the');
    Say('      run is strict, so the case was not tested');
    ExitCode := TEST_FAILED;
  end
  else
  begin
    Say('skipped: the block could not be steered onto a multiple of 4 GiB');
    ExitCode := TEST_PASSED;
  end;
{$ELSE}
  Say('skipped: the routine under test exists only in the 64-bit Windows code path');
  ExitCode := TEST_PASSED;
{$ENDIF}
end.
