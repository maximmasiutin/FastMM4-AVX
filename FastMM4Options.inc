{

Fast Memory Manager: Options Include File

Set the default options for FastMM here.

}

{---------------------------Miscellaneous Options-----------------------------}

{Enable Align16Bytes define to align all data blocks on 16 byte boundaries,
 or enable Align32Bytes define to align all blocks on 32 byte boundaries,
 so aligned SSE instructions can be used safely.

 If neither of these options are enabled, then some of the
 smallest block sizes will be 8-byte aligned instead which may result in a
 reduction in memory usage.

 Even when small blocks are aligned by 8 bytes
 (no Align16Bytes or Align32Bytes are defined),
 Medium and large blocks are always 16-byte aligned.

 If you enable AVX, then the alignment will always be 32 bytes. However, if your
 CPU supports "Fast Short REP MOVSB" (Ice Lake or newer), you can disable AVX,
 and align by just 8 bytes, and this may even be faster because less memory is
 wasted on alignment}

{.$define Align16Bytes}
{.$define Align32Bytes}


{Enable to use faster fixed-size move routines when upsizing small blocks.
 These routines are much faster than the Borland RTL move procedure since they
 are optimized to move a fixed number of bytes. This option may be used
 together with the FastMove library for even better performance.
 You may define "DontUseCustomFixedSizeMoveRoutines" to undef this option}

{$define UseCustomFixedSizeMoveRoutines}


{Enable this option to use an optimized procedure for moving a memory block of
 an arbitrary size. Disable this option when using the Fastcode move
 ("FastMove") library. Using the Fastcode move library allows your whole
 application to gain from faster move routines, not just the memory manager. It
 is thus recommended that you use the Fastcode move library in conjunction with
 this memory manager and disable this option.
 You may define "DontUseCustomVariableSizeMoveRoutines" to undef this option.}

{$define UseCustomVariableSizeMoveRoutines}


{Enable this option to only install FastMM as the memory manager when the
 application is running inside the Delphi IDE. This is useful when you want
 to deploy the same EXE that you use for testing, but only want the debugging
 features active on development machines. When this option is enabled and
 the application is not being run inside the IDE debugger, then the default
 Delphi memory manager will be used (which, since Delphi 2006, is FastMM
 without FullDebugMode.}

{.$define InstallOnlyIfRunningInIDE}


{Due to QC#14070 ("Delphi IDE attempts to free memory after the shutdown code
 of borlndmm.dll has been called"), FastMM cannot be uninstalled safely when
 used inside a replacement borlndmm.dll for the IDE. Setting this option will
 circumvent this problem by never uninstalling the memory manager.}

{.$define NeverUninstall}


{Set this option when you use runtime packages in this application or library.
 This will automatically set the "AssumeMultiThreaded" option. Note that you
 have to ensure that FastMM is finalized after all live pointers have been
 freed - failure to do so will result in a large leak report followed by a lot
 of A/Vs. (See the FAQ for more detail.) You may have to combine this option
 with the NeverUninstall option.}

{.$define UseRuntimePackages}



{-----------------------Concurrency Management Options------------------------}

{Enable to always assume that the application is multithreaded. Enabling this
 option will cause a significant performance hit with single threaded
 applications. Enable if you are using multi-threaded third-party tools that do
 not properly set the IsMultiThread variable. Also set this option if you are
 going to share this memory manager between a single threaded application and a
 multi-threaded DLL. Since the primary goal of FastMM4-AVX is improvement in
 multi-threaded applications, this option is enabled by default. However, if you
 know for sure that your application is Single-Threaded, undefine this to improve
 performance - this will save you from unnecessary locking!
 You can define "ForceSingleThreaded" to undefine "AssumeMultiThreaded"}

{$define AssumeMultiThreaded}


{Enable to always assume that the CPU supports "pause" instruction and Windows
supports SwitchToThread() API call. This option has no effect for 64-bit target,
since it is always assumed under 64-bit that both "pause" and SwitchToThread()
are supported. So it is only relevant for 32-bit platforms with very old CPUs.
If you are sure that "pause" and SwitchToThread() are always available, the
program may skip checking and improve speed. However, if you define
"DisablePauseAndSwitchToThread", then "AssumePauseAndSwitchToThreadAvailable"
will be automatically undefined}

{.$define AssumePauseAndSwitchToThreadAvailable}


{ If you disable "pause" and SwitchToThread() by defining the
DisablePauseAndSwitchToThread, then EnterCriticalSection/LeaveCriticalSection
calls will be used instead }

{.$define DisablePauseAndSwitchToThread}


{Enable this option to not call Sleep when a thread contention occurs. This
 option will improve performance if the ratio of the number of active threads
 to the number of CPU cores is low (typically < 2). With this option set a
 thread will usually enter a "busy waiting" loop instead of relinquishing its
 timeslice when a thread contention occurs, unless UseSwitchToThread is
 also defined (see below) in which case it will call SwitchToThread instead of
 Sleep.

*** Note: This option was added in FastMM4 version 4.68,
    is provided only if you wish to restore old
    functionality (e.g. for testing, etc.), and is not recommended
    for FastMM4-AVX, since it provides suboptimal performance compared
    to the new locking mechanism implemented in the FastMM4-AVX.
This option has no effect when SmallBlocksLockedCriticalSection/
MediumBlocksLockedCriticalSection/LargeBlocksLockedCriticalSection is enabled}

{.$define NeverSleepOnThreadContention}


{Set this option to call SwitchToThread instead of sitting in a "busy waiting"
 loop when a thread contention occurs. This is used in conjunction with the
 NeverSleepOnThreadContention option, and has no effect unless
 NeverSleepOnThreadContention is also defined. This option may improve
 performance with many CPU cores and/or threads of different priorities. Note
 that the SwitchToThread API call is only available on Windows 2000 and later,
 but FastMM4 loads it dynamically, so it would not fail even under very old
 versions of Windows.

*** Note: This option was added in FastMM4 version 4.97,
    is provided only if you wish to restore old
    functionality (e.g. for testing, etc.), and is not recommended
    for FastMM4-AVX, since it provides suboptimal performance compared
    to the new locking mechanism implemented in the FastMM4-AVX.
This option has no effect when SmallBlocksLockedCriticalSection/
MediumBlocksLockedCriticalSection/LargeBlocksLockedCriticalSection is enabled}

{.$define UseSwitchToThread}


{This option uses a simpler instruction to acquire a lock: "lock xchg", instead
of "lock cmpxchg" used in earlier versions of FastMM4: there is actually no
reason to use "cmpxchg", because  the simple instruction - "xchg" - perfectly
suits our need. Although "xchg" has exactly the same latency and costs in terms
of CPU cycles as "cmpxchg", it is just simpler way to do the lock that we need,
and, according to the Occam's razor principle, simple things are better. If you
wish to restore old functionality of FastMM4 version 4.992, disable this option,
e.g. by defining "DontUseSimplifiedInterlockedExchangeByte".

The claim of equal cost above is not measured here for this pair. What has been
measured is a neighbouring pair, and it points the same way: "lock add [mem]"
and "xchg reg, [mem]" come out at the same 17.8 cycles on a Haswell-DT Core
i5-4430 and the same 16.8 cycles on a Kaby Lake-S Core i7-7700K, against 5.0 and
5.6 cycles for the non-locking "add [mem], reg" on those same parts. So the lock
is what costs and the choice of locked instruction did not move the figure for
those two. That table does not include "lock cmpxchg", so it supports the
reasoning behind this option rather than the option itself, see
https://stackoverflow.com/a/44959466/6910868 }

{$define SimplifiedInterlockedExchangeByte}


{These 3 options make FastMM4-AVX use a new approach to waiting for a lock:
CriticalSections or "pause"-based spin-wait loops instead of Sleep() or
SwitchToThread().
Using Sleep(0) or SwitchToThread() while waiting for a lock is a default
approach in the original version of FastMM.
With the new approach, the Sleep() will never be called on the small, medium
and large block locks these 3 options cover, and SwitchToThread()
may only be called after 5000 iterations of the "pause"-based spin-wait loop.
The statement is about those three locks and not about every lock in the unit:
TStaticCollector.Lock in FastMM4DataCollector.pas keeps the older shape, and
calls Sleep(0) and Sleep(1) by default, or SwitchToThread() when
NeverSleepOnThreadContention and UseSwitchToThread are defined. That collector
is compiled for lock contention logging rather than for allocation, so it is
not on the path these 3 options are chosen for.
That count is a number of iterations and not a number of cycles and not an
amount of time: Intel gives "pause" about 10 cycles on the microarchitectures
before Skylake and as many as 140 on Skylake itself, so the same 5000
iterations are a different wait on every part this is compiled for. The
constant is cPauseSpinWaitLoopCount in the main .pas file, where the same
point is made beside it.
Testing has shown that the new approach provides significant gain in
multi-threaded scenarios, especially in situations when the number of threads
working with the memory manager is the same or higher than the number of
physical cores.
"pause"-based spin-wait loops implemented as "test, test-and-set" are more
CPU-friendly and have lower latency than Sleep() or SwitchToThread() while the
wait is short. A Critical Section shares that property while it is uncontended,
where entering it is one interlocked operation in user mode, and while
contention resolves within its spin count, the case the spin count exists for:
only once the spin count is exhausted does it wait on a semaphore and pay the
same kernel transition, which InitializeCriticalSectionAndSpinCount documents at
https://learn.microsoft.com/en-us/windows/win32/api/synchapi/nf-synchapi-initializecriticalsectionandspincount
The two costs being traded
are of very different sizes: each Sleep() or SwitchToThread() call can pay a
context switch of 10000 cycles or more and a ring 3 to ring 0 transition of 1000 or
more, where the "pause" instruction costs about 10 cycles before Skylake and as
many as 140 from Skylake on. The measurements are at:
https://stackoverflow.com/a/44875567/6910868

Which of the two wins therefore depends on how long the lock is actually held,
and the Intel manual quoted there puts the boundary at waits of a few hundred
cycles, beyond which yielding to the operating system is the better trade.

When these options are enabled, FastMM4-AVX checks:
 - whether the CPU supports SSE2 and thus the "pause" instruction, and
 - whether the operating system has the SwitchToThread() API call, and,
if both of the above conditions are met, uses
"pause"-based spin-wait loops for 5000 iterations and then
SwitchToThread() instead of critical sections; If a CPU doesn't have the
"pause" instruction or Windows doesn't have the SwitchToThread() API
function, it will use EnterCriticalSection/LeaveCriticalSection.

If you would not define the 3 options below, you will get the locking
mechanism from the original FastMM4.

Since these options are defined by default, you may define
DontUseSmallBlocksLockedCriticalSection,
DontUseMediumBlocksLockedCriticalSection and
DontUseLargeBlocksLockedCriticalSection, respectively, to undefine these
options }

{$define SmallBlocksLockedCriticalSection}
{$define MediumBlocksLockedCriticalSection}
{$define LargeBlocksLockedCriticalSection}



{ Use this option if you need that releasing a lock on data structure,
i.e. writing to a synchronization variable, to use a locked memory exchange
(xchg, which locks implicitly with a memory operand) rather than just the
normal memory store (mov).
Using a locked memory exchange to release a lock on data structure is
an old approach of the original FastMM4, and is not recommended
for FastMM4-AVX. Look for "using normal memory store" in the comment section
at the beginning of the main .pas file for the discussion, and see
https://stackoverflow.com/a/79993726
for why the plain store is safe for a correctly synchronized unlock and what
the locked exchange costs. One diagnostic is stronger under this option: with
DebugReleaseLockByte active under DEBUG or FullDebugMode, the atomic exchange
keeps the double-release check reliable where the plain store can let two
erroneous concurrent releases both pass, as the comment above ReleaseLockByte
in the main .pas file explains }

{.$define InterlockedRelease}


{-----------------------------Debugging Options-------------------------------}

{Enable this option to suppress the generation of debug info for the
 FastMM4.pas unit. This will prevent the integrated debugger from stepping into
 the memory manager code.}

 {.$define NoDebugInfo}


{Enable this option to suppress the display of all message dialogs. This is
 useful in service applications that should not be interrupted.}

 {.$define NoMessageBoxes}


{Set this option to use the Windows API OutputDebugString procedure to output
 debug strings on startup/shutdown and when errors occur.}

 {.$define UseOutputDebugString}


{Set this option to use the assembly language version of GetMem and FreeMem
 which is faster than the pascal version. Disable only for debugging purposes.
 Setting the CheckHeapForCorruption option automatically disables this option.
 You may also define DontUseASMVersion to disable this option. }

{$define ASMVersion}


{Set this option to disable any inline assembly at all. However, it would not
be able to use efficient locking without inline assembly.}

{.$define PurePascal}


{Define the "EnableAsmCodeAlign" to allow using the align assembler directive
 for the 32-bit or 64-bit inline assembly.

 The two compilers spell that directive differently, and this unit emits
 whichever the compiler in use accepts: FreePascal takes a bare "align 4" and
 Delphi takes the dotted ".align 4". The "AsmAlNodot" symbol selects the bare
 form and is defined for FreePascal only, so a sentence naming one spelling for
 both compilers is describing neither of them.

 Delphi 32-bit or 64-bit compiler incorrectly encodes conditional jumps
 (used 6-byte instructions instead of just 2 bytes, so it prevents branch
 predictions. So for Embarcadero (former Borland) 32-bit or 64-bit
 Delphi, EnableAsmCodeAlign will have no effect. However, under FreePascal
 it turns the alignment on, emitted there as "align".

 "ForceAsmCodeAlign" is honoured under FreePascal, and under Delphi only from
 XE2 onwards. On older Delphi it is a no-op rather than an override of the
 paragraph above, because the assembler there has no align directive to emit:
 the ".align" pseudo-instruction and its CODEALIGN equivalent arrived in Delphi
 XE, and on Delphi 7 ".align 4" is rejected as an inline assembler syntax error
 while a bare "align 4" is an undeclared identifier. So on those compilers the
 define used to break the build instead of aligning anything. That was issue 81.
 Delphi XE itself is treated as not having it, one version more cautious than
 the documentation requires, because XE2 is the version boundary this unit
 already detects.

 To disable this option, define "DisableAsmCodeAlign",
 which affects both "EnableAsmCodeAlign" and "ForceAsmCodeAlign" }


{$define EnableAsmCodeAlign}
{.$define ForceAsmCodeAlign}


{Allow pascal code alignment, use "DisablePasCodeAlign" to disable this option}

{$define PasCodeAlign}


{FastMM always catches attempts to free the same memory block twice, however it
 can also check for corruption of the memory heap (typically due to the user
 program overwriting the bounds of allocated memory). These checks are
 expensive, and this option should thus only be used for debugging purposes.
 If this option is set then the ASMVersion option is automatically disabled.}

{.$define CheckHeapForCorruption}


{Enable this option to catch attempts to perform MM operations after FastMM has
 been uninstalled. With this option set when FastMM is uninstalled it will not
 install the previous MM, but instead a dummy MM handler that throws an error
 if any MM operation is attempted. This will catch attempts to use the MM
 after FastMM has been uninstalled.
 You may define "DontDetectMMOperationsAfterUninstall" to disable this option}

{$define DetectMMOperationsAfterUninstall}


{Set the following option to do extensive checking of all memory blocks. All
 blocks are padded with both a header and trailer that are used to verify the
 integrity of the heap. Freed blocks are also cleared to ensure that they
 cannot be reused after being freed. This option slows down memory operations
 dramatically and should only be used to debug an application that is
 overwriting memory or reusing freed pointers. Setting this option
 automatically enables CheckHeapForCorruption and disables ASMVersion.
 Very important: If you enable this option your application will require the
 FastMM_FullDebugMode.dll library. If this library is not available you will
 get an error on startup.}

{.$define FullDebugMode}


  {Set this option to perform "raw" stack traces, i.e. check all entries on the
   stack for valid return addresses. Note that this is significantly slower
   than using the stack frame tracing method, but is usually more complete. Has
   no effect unless FullDebugMode is enabled}

  {.$define RawStackTraces}


  {Set this option to check for user code that uses an interface of a freed
   object. Note that this will disable the checking of blocks modified after
   being freed (the two are not compatible). This option has no effect if
   FullDebugMode is not also enabled.}

  {.$define CatchUseOfFreedInterfaces}


  {Set this option to log all errors to a text file in the same folder as the
   application. Memory errors (with the FullDebugMode option set) will be
   appended to the log file. Has no effect if "FullDebugMode" is not set.}

  {$define LogErrorsToFile}


  {Set this option to log all memory leaks to a text file in the same folder as
   the application. Memory leak reports (with the FullDebugMode option set)
   will be appended to the log file. Has no effect if "LogErrorsToFile" and
   "FullDebugMode" are not also set. Note that usually all leaks are always
   logged, even if they are "expected" leaks registered through
   AddExpectedMemoryLeaks. Expected leaks registered by pointer may be excluded
   through the HideExpectedLeaksRegisteredByPointer option.}

  {$define LogMemoryLeakDetailToFile}


  {Deletes the error log file on startup. No effect if LogErrorsToFile is not
   also set.}

  {.$define ClearLogFileOnStartup}


  {Loads the FASTMM_FullDebugMode.dll dynamically. If the DLL cannot be found
   then stack traces will not be available. Note that this may cause problems
   due to a changed DLL unload order when sharing the memory manager. Use with
   care.}

  {.$define LoadDebugDLLDynamically}
	
  {.$define MemoryLoadLibrarySupport}
  {Uses MemoryLoadLibrary to allow loading FastMM_FullDebugMode.dll from 
  Resource if no DLL is found.}
 
  {.$define IncludeResource}
  (*Include Platform depending FullDebugMode.dll in JCLDebug-Mode.
	This has no effect without LoadDebugDLLDynamically or MemoryLoadLibrarySupport.
  If not defined linking can be done from Project-File:
  {$IFDEF Win64}
    {$R FastMM_FullDebugMode64.res}
  {$ELSE}
    {$R FastMM_FullDebugMode.res}
  {$ENDIF}	
  *)
	
  {.$define IncludeResource_madExcept}
  (*Include Platform depending FullDebugMode.dll in madExcept-Mode.
	This has no effect without LoadDebugDLLDynamically or MemoryLoadLibrarySupport.
  If not defined linking can be done from Project-File:
  {$IFDEF Win64}
    {$R FastMM_FullDebugMode_madExcept64.res}
  {$ELSE}
    {$R FastMM_FullDebugMode_madExcept.res}
  {$ENDIF}
  *)		

    {.$define DoNotInstallIfDLLMissing}
    {If the FastMM_FullDebugMode.dll file is not available then FastMM will not
     install itself. No effect unless FullDebugMode and LoadDebugDLLDynamically
     are also defined.}

    {$define RestrictDebugDLLLoadPath}
    {Allow to load debug dll only from host module directory. On by default:
     a load by bare name also searches the current directory and the PATH, so
     a file of that name placed in either would be loaded into the process
     whenever the module directory holds no copy. No effect unless
     LoadDebugDLLDynamically is also defined; a DLL that is linked statically
     is found by the operating system loader before any of this code runs.
     Windows only: the option is switched off on POSIX targets, where the
     library is loaded by name as before.}


  {FastMM usually allocates large blocks from the topmost available address and
   medium and small blocks from the lowest available address (This reduces
   fragmentation somewhat). With this option set all blocks are always
   allocated from the highest available address. If the process has a >2GB
   address space and contains bad pointer arithmetic code, this option should
   help to catch those errors sooner.}

  {$define AlwaysAllocateTopDown}


  {Disables the logging of memory dumps together with the other detail for
   memory errors.}

  {.$define DisableLoggingOfMemoryDumps}


  {If FastMM encounters a problem with a memory block inside the FullDebugMode
   FreeMem handler then an "invalid pointer operation" exception will usually
   be raised. If the FreeMem occurs while another exception is being handled
   (perhaps in the try.. finally code) then the original exception will be
   lost. With this option set FastMM will ignore errors inside FreeMem when an
   exception is being handled, thus allowing the original exception to
   propagate.}

  {$define SuppressFreeMemErrorsInsideException}


  {Adds support for notification of memory manager events in FullDebugMode.
   With this define set, the application may assign the OnDebugGetMemFinish,
   OnDebugFreeMemStart, etc. callbacks in order to be notified when the
   particular memory manager event occurs.}

  {.$define FullDebugModeCallBacks}



{---------------------------Memory Leak Reporting-----------------------------}

{Set the option EnableMemoryLeakReporting to enable reporting of memory leaks.
Combine it with the two options below for further fine-tuning.}

{$ifndef DisableMemoryLeakReporting}
{$define EnableMemoryLeakReporting}
{$endif}


  {Set this option to suppress the display and logging of expected memory leaks
   that were registered by pointer. Leaks registered by size or class are often
   ambiguous, so these expected leaks are always logged to file (in
   FullDebugMode with the LogMemoryLeakDetailToFile option set) and are never
   hidden from the leak display if there are more leaks than are expected.}

  {$define HideExpectedLeaksRegisteredByPointer}


  {Set this option to require the presence of the Delphi IDE to report memory
   leaks. This option has no effect if the option "EnableMemoryLeakReporting"
   is not also set.}

  {.$define RequireIDEPresenceForLeakReporting}


  {Set this option to require the program to be run inside the IDE debugger to
   report memory leaks. This option has no effect if the option
   "EnableMemoryLeakReporting" is not also set. Note that this option does not
   work with libraries, only EXE projects.}

  {$define RequireDebuggerPresenceForLeakReporting}


  {Set this option to require the presence of debug info ($D+ option) in the
   compiled unit to perform memory leak checking. This option has no effect if
   the option "EnableMemoryLeakReporting" is not also set.}

  {.$define RequireDebugInfoForLeakReporting}


  {Set this option to enable manual control of the memory leak report. When
   this option is set the ReportMemoryLeaksOnShutdown variable (default = false)
   may be changed to select whether leak reporting should be done or not. When
   this option is selected then both the variable must be set to true and the
   other leak checking options must be applicable for the leak checking to be
   done.}

  {.$define ManualLeakReportingControl}


  {Set this option to disable the display of the hint below the memory leak
   message.}

  {.$define HideMemoryLeakHintMessage}


  {Set this option to use QualifiedClassName equivalent instead of ClassName
   equivalent during memory leak reporting.
   This is useful for duplicate class names (like EConversionError, which is in
   units Data.DBXJSONReflect, REST.JsonReflect and System.ConvUtils,
   or TClipboard being in Vcl.Clipbrd and WinAPI.ApplicationModel.DataTransfer }

  {$define EnableMemoryLeakReportingUsesQualifiedClassName}


{--------------------------Instruction Set Options----------------------------}

{Set this option to enable the use of MMX instructions in the 32-bit variable
 size move routines, so if UseCustomVariableSizeMoveRoutines is not set then
 this option has no effect. It is off by default, as it is in the original
 FastMM4: the MMX registers are the x87 registers, and the emms that ends an
 MMX move marks all eight of them empty, so a caller that holds values on the
 x87 stack across a reallocation loses them. With the option off, a CPU without
 ERMS is served by rep movsd, which touches no floating point state and also
 runs on AMD K5, Pentium I and earlier CPUs.}

{.$define EnableMMX}


{$ifndef DontForceMMX}

  {Set this option (ForceMMX) to force the use of MMX instructions without checking
   whether the CPU supports it. If this option is disabled then the CPU will be
   checked for compatibility first, and if MMX is not supported it will fall
   back to the rep movsd code. Has no effect unless EnableMMX is also set.}
  {$define ForceMMX}

{$endif}

{$ifndef DisableAVX}

  {Set this option (EnableAVX) to enable use of AVX instructions under 64-bit mode.
  This option has no effect under 32-bit mode. If enabled, the code will check
  whether the CPU supports AVX or AVX2, and, if yes, will use the 32-byte YMM
  registers for faster memory copy. Besides that, if this option is enabled,
  all allocated memory blocks will be aligned by 32 bytes, that will incur
  addition memory consumption overhead. Besides that, with this option, memory
  copy will be slightly more secure, because all XMM/YMM registers used to copy
  memory will be cleared by vxorps/vpxor at the end of a copy routine, so the
  leftovers of the copied memory data will not be kept in the XMM/YMM registers
  and will not be exposed. This option properly handles AVX-SSE transitions to not
  incur the transition penalties, only calls vzeroupper under AVX1, but not under
  AVX2, since it slows down subsequent SSE code under Kaby Lake}

  {$define EnableAVX}

{$endif}


{$ifdef EnableAVX}
  {If AVX is enabled, you can optionally disable one or more
  of the following AVX modes:
  - the first version - initial AVX (DisableAVX1); or
  - the second version AVX2 (DisableAVX2); or
  - AVX-512 (DisableAVX512);
  but you cannot disable all of the above modes at once.

  If you define DisableAVX1, it will not add to FastMM4 the instructions from
  the initial (first) version of the Advanced Vector Extensions instruction set,
  officially called just "AVX", proposed by Intel in March 2008 and first
  supported by Intel with the Sandy Bridge processor shipping in Q1 2011
  and later, on by AMD with the Bulldozer processor shipping in Q3 2011.

  If you define DisableAVX2, it will not add to FastMM4 the instructions from
  the second version of the Advanced Vector Extensions - officially called
  "AVX2", also known as Haswell New Instructions, which is an expansion of the
  AVX instruction set introduced in Intel's Haswell microarchitecture.
  Intel has shipped first processors with AVX2 on June 2, 2013: Core i7 4770,
  Core i5 4670, etc., and AMD has shipped first processors with AVX in Q2 2015
  (Carrizo processor). AMD Ryzen processor (Q1 2017) also supports AVX2.
  We use separate code for AVX1 and AVX2 because AVX2 doesn't use "vzeroupper"
  and uses the new, faster instruction "vpxor" which was not available in the
  initial AVX, which, in its turn, uses "vxorps" and "vzeroupper" before and
  after any AVX code to counteract the AVX-SSE transition penalties.
  FastMM4 checks whether AVX2 is supported by the CPU, and, if supported, never
  calls AVX1 functions, since calling "vzeroupper" even once in a thread
  significantly slows down all subsequent SSE code, which is not documented:
  neither in the Intel 64 and IA-32 Architectures Software Developers Manual
  nor in the Intel 64 and IA-32 Architectures Optimization Reference Manual.

  The code of AVX1 is grouped separately from the code of AVX2, to not scatter
  the cache}


  {.$define DisableAVX1}
  {.$define DisableAVX2}
  {.$define DisableAVX512}
{$endif}


{$ifndef DisableERMS}

  {Set this option (EnableERMS) to enable Enhanced Rep Movsb/Stosb CPU feature,
  which improves speed of medium and large block memory copy
  under 32-bit or 64-bit modes after checking the corresponding CPUID bit}

  {$define EnableERMS}

{$endif}


{$ifndef DisableFSRM}

  {Set this option (EnableFSRM) to enable Fast Short REP MOVSB CPU feature,
  introduced by the Ice Lake microarchitecture, which improves speed of small
  block memory copy under 64-bit mode after checking the corresponding CPUID bit}

  {$define EnableFSRM}

{$endif}

{$ifndef DisableWaitPKG}

  {Set this option (EnableWaitPKG) to enable user mode wait (WaitPKG)
  instructions: umonitor/umwait, introduced by Alder Lake microarchitecture,
  launched in 2021, to wait for a synchronization variable
  instead of pause-based loop;
  however these instructions for FastMM synchronization are not as efficient
  as pause-based loop, so only enable it if your tests show clear benefit
  in your scenarios.
  A worked umonitor/umwait spin-wait loop, and how it stands in for a
  pause-based test-test-and-set loop, is at
  https://stackoverflow.com/a/78095037/6910868 }

  {.$define EnableWaitPKG}
{$endif}

{-----------------------Memory Manager Sharing Options------------------------}

{Allow sharing of the memory manager between a main application and DLLs that
 were also compiled with FastMM. This allows you to pass dynamic arrays and
 long strings to DLL functions provided both are compiled to use FastMM.
 Sharing will only work if the library that is supposed to share the memory
 manager was compiled with the "AttemptToUseSharedMM" option set. Note that if
 the main application is single threaded and the DLL is multi-threaded that you
 have to set the IsMultiThread variable in the main application to true or it
 will crash when a thread contention occurs. Note that statically linked DLL
 files are initialized before the main application, so the main application may
 well end up sharing a statically loaded DLL's memory manager and not the other
 way around. }

{.$define ShareMM}


  {Allow sharing of the memory manager by a DLL with other DLLs (or the main
   application if this is a statically loaded DLL) that were also compiled with
   FastMM. Set this option with care in dynamically loaded DLLs, because if the
   DLL that is sharing its MM is unloaded and any other DLL is still sharing
   the MM then the application will crash. This setting is only relevant for
   DLL libraries and requires ShareMM to also be set to have any effect.
   Sharing will only work if the library that is supposed to share the memory
   manager was compiled with the "AttemptToUseSharedMM" option set. Note that
   if DLLs are statically linked then they will be initialized before the main
   application and then the DLL will in fact share its MM with the main
   application. This option has no effect unless ShareMM is also set.}

  {.$define ShareMMIfLibrary}


{Define this to attempt to share the MM of the main application or other loaded
 DLLs in the same process that were compiled with ShareMM set. When sharing a
 memory manager, memory leaks caused by the sharer will not be freed
 automatically. Take into account that statically linked DLLs are initialized
 before the main application, so set the sharing options accordingly.}

{.$define AttemptToUseSharedMM}


{Define this to enable backward compatibility for the memory manager sharing
 mechanism used by Delphi 2006 and 2007, as well as older FastMM versions.}

 {$define EnableBackwardCompatibleMMSharing}



{-----------------------Security Options------------------------}

{Windows clears physical memory before reusing it in another process. However,
 it is not known how quickly this clearing is performed, so it is conceivable
 that confidential data may linger in physical memory longer than absolutely
 necessary. If you're paranoid about this kind of thing, enable this option to
 clear all freed memory before returning it to the operating system. Note that
 this incurs a noticeable performance hit.}

{.$define ClearMemoryBeforeReturningToOS}


{With this option enabled freed memory will immediately be cleared inside the
 FreeMem routine. This incurs a big performance hit, but may be worthwhile for
 additional peace of mind when working with highly sensitive data. This option
 supersedes the ClearMemoryBeforeReturningToOS option.}

{.$define AlwaysClearFreedMemory}



{-----------------------Foreign Pointer Compatibility-------------------------}

{On some platforms (notably Delphi/Linux), the runtime library may call
 FreeMem for pointers that were allocated by a foreign allocator (e.g. the
 C runtime's malloc) rather than by FastMM. When such a pointer reaches
 FreeMediumBlock, its block header typically has an invalid size (e.g. zero),
 which FastMM's guards detect.

 By default, FastMM raises a fatal error (reInvalidPtr) when it encounters
 an invalid block header. This is the safest behavior because it prevents
 silent heap corruption.

 Enable SoftInvalidFreeMem to make FastMM return 0 (success) instead of
 raising a fatal exception when it detects an invalid pointer. This applies
 to all detection paths: invalid or out-of-range block size in
 FreeMediumBlock, foreign BlockType pointer in the small block path of
 FastFreeMem, and double-free or invalid-pointer detections in FastFreeMem
 (Pascal and ASM). Must return 0 because Delphi _FreeMem checks
 "if Result <> 0 then Error(reInvalidPtr)", so returning -1 would still
 cause a fatal error. This allows the application to continue running at
 the cost of masking potential real corruption errors.

 Known scenarios where this is needed:
 - Delphi/Linux: System.Internal.Icu.GetFncAddress calls TMarshal.FreeMem
   for memory allocated by the ICU C shared library (issue #39). The glibc
   chunk header is misinterpreted as a medium block with size 0.
 - Any platform where third-party native libraries allocate memory via C
   malloc and the Delphi RTL frees it through the Pascal memory manager.

 You can enable this option in FastMM4Options.inc or pass it as a compiler
 define: -dSoftInvalidFreeMem}

{.$define SoftInvalidFreeMem}

{Auto-enable SoftInvalidFreeMem on Delphi for Linux. The Delphi RTL on Linux
 calls FreeMem on pointers allocated by the C runtime (e.g. ICU shared library
 via System.Internal.Icu.GetFncAddress), which causes misinterpretation of
 glibc chunk headers. FPC on Linux does not exhibit this issue. See issue #39.
 To opt out of the auto-enable (e.g. for strict corruption detection during
 debugging), define DisableAutoSoftInvalidFreeMem as a compiler flag or here:}

{.$define DisableAutoSoftInvalidFreeMem}

{$IFDEF LINUX}
  {$IFNDEF FPC}
    {$IFNDEF DisableAutoSoftInvalidFreeMem}
      {$DEFINE SoftInvalidFreeMem}
    {$ENDIF}
  {$ENDIF}
{$ENDIF}

{When SoftInvalidFreeMem is active, FastMM must stay installed through process
 shutdown to handle late FreeMem calls from units that finalize after FastMM
 (e.g. System.Classes pulled in by System.SyncObjs). This is the same problem
 as QC#14070 for BCB/IDE (see NeverUninstall documentation above).}
{$IFDEF SoftInvalidFreeMem}
  {$DEFINE NeverUninstall}
{$ENDIF}

{----------------------------Lock Contention Logging--------------------------}

{Define this to lock stack traces for all occasions where GetMem/FreeMem
 go to sleep because of lock contention (IOW, when memory manager is already
 locked by another thread). At the end of the program execution top 10 sites
 (locations with highest occurrence) will be logged to the _MemoryManager_EventLog.txt
 file.
 This options works with FullDebugMode or without it, but requires
 FastMM_FullDebugMode.dll to be present in both cases.}

{.$define LogLockContention}

{If a block cannot be released immediately during a FreeMem call the block will
 added to a list of blocks that will be freed later, either in the background cleanup
 thread or during the next call to FreeMem.}

{.$define UseReleaseStack}

{--------------------------------Option Grouping------------------------------}

{Enabling this option enables FullDebugMode, InstallOnlyIfRunningInIDE and
 LoadDebugDLLDynamically. Consequently, FastMM will install itself in
 FullDebugMode if the application is being debugged inside the Delphi IDE.
 Otherwise the default Delphi memory manager will be used (which is equivalent
 to the non-FullDebugMode FastMM since Delphi 2006.)}

{.$define FullDebugModeInIDE}


{Combines the FullDebugMode, LoadDebugDLLDynamically and
 DoNotInstallIfDLLMissing options. Consequently FastMM will only be installed
 (In FullDebugMode) when the FastMM_FullDebugMode.dll file is available. This
 is useful when the same executable will be distributed for both debugging as
 well as deployment.}

{.$define FullDebugModeWhenDLLAvailable}


{Group the options you use for release and debug versions below}
{$ifdef Release}
  {Specify the options you use for release versions below}
  {.$undef FullDebugMode}
  {.$undef CheckHeapForCorruption}
  {.$define ASMVersion}
  {.$undef EnableMemoryLeakReporting}
  {.$undef UseOutputDebugString}
{$else}
  {Specify the options you use for debugging below}
  {.$define FullDebugMode}
  {.$define EnableMemoryLeakReporting}
  {.$define UseOutputDebugString}
{$endif}

{--------------------Compilation Options For borlndmm.dll---------------------}
{If you're compiling the replacement borlndmm.dll, set the defines below
 for the kind of dll you require.}

{Set this option when compiling the borlndmm.dll}
{.$define borlndmmdll}

{Set this option if the dll will be used by the Delphi IDE}
{.$define dllforide}

{Set this option if you're compiling a debug dll}
{.$define debugdll}

{Do not change anything below this line}
{$ifdef borlndmmdll}
  {$define AssumeMultiThreaded}
  {$undef HideExpectedLeaksRegisteredByPointer}
  {$undef RequireDebuggerPresenceForLeakReporting}
  {$undef RequireDebugInfoForLeakReporting}
  {$define DetectMMOperationsAfterUninstall}
  {$undef ManualLeakReportingControl}
  {$undef ShareMM}
  {$undef AttemptToUseSharedMM}
  {$ifdef dllforide}
    {$define NeverUninstall}
    {$define HideMemoryLeakHintMessage}
    {$undef RequireIDEPresenceForLeakReporting}
    {$ifndef debugdll}
      {$undef EnableMemoryLeakReporting}
    {$endif}
  {$else}
    {$define EnableMemoryLeakReporting}
    {$undef NeverUninstall}
    {$undef HideMemoryLeakHintMessage}
    {$define RequireIDEPresenceForLeakReporting}
  {$endif}
  {$ifdef debugdll}
    {$define FullDebugMode}
    {$define RawStackTraces}
    {$undef CatchUseOfFreedInterfaces}
    {$define LogErrorsToFile}
    {$define LogMemoryLeakDetailToFile}
    {$undef ClearLogFileOnStartup}
  {$else}
    {$undef FullDebugMode}
  {$endif}
{$endif}

{Move BCB related definitions here, because CB2006/CB2007 can build borlndmm.dll
 for tracing memory leaks in BCB applications with "Build with Dynamic RTL"
 switched on}
{------------------------------Patch BCB Terminate----------------------------}
{To enable the patching for BCB to make uninstallation and leak reporting
 possible, you may need to add "BCB" definition
 in "Project Options->Pascal/Delphi Compiler->Defines".
 (Thanks to JiYuan Xie for implementing this.)}

{$ifdef BCB}
  {$ifdef CheckHeapForCorruption}
    {$define PatchBCBTerminate}
  {$else}
    {$ifdef DetectMMOperationsAfterUninstall}
      {$define PatchBCBTerminate}
    {$else}
       {$ifdef EnableMemoryLeakReporting}
         {$define PatchBCBTerminate}
       {$endif}
    {$endif}
  {$endif}

  {$ifdef PatchBCBTerminate}
    {$define CheckCppObjectType}
    {$undef CheckCppObjectTypeEnabled}

    {$ifdef CheckCppObjectType}
      {$define CheckCppObjectTypeEnabled}
    {$endif}

    {Turn off "CheckCppObjectTypeEnabled" option if neither "CheckHeapForCorruption"
     option or "EnableMemoryLeakReporting" option were defined.}
    {$ifdef CheckHeapForCorruption}
    {$else}
      {$ifdef EnableMemoryLeakReporting}
      {$else}
        {$undef CheckCppObjectTypeEnabled}
      {$endif}
    {$endif}
  {$endif}
{$endif}
