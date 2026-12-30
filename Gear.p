UNIT Gear;

INTERFACE

	USES
		Types, Memory, Quickdraw, Fonts, Events, Windows, Resources, ToolUtils, OSUtils, OSEvents, Errors, Files, Traps, Sound,
			GestaltEqu, Folders;

	CONST
		kSndFill = 200;
		kSndCross = 201;
		kSndErase = 202;
		kSndWrong = 203;
		kSndWarn = 205;
		kSndSolved = 206;
		kSndTimeUp = 207;
		kSndBegin = 208;
		kSndChosen = 209;

		kNoTune = 0;
		kTitleTune = 128;
		kFolderTune = 129;
		kPuzzleTune = 130;		{ 131 and 132 are the harder levels }

		kInkBlack = 0;
		kInkLine = 1;
		kInkPale = 2;
		kInkTint = 3;
		kInkDim = 4;
		kInkDesk = 5;

	VAR
		gSoundOn, gMusicOn: BOOLEAN;
		gHurry: BOOLEAN;
		gHasColorQD: BOOLEAN;
		gColor: BOOLEAN;
		gHasWNE: BOOLEAN;

	PROCEDURE InitGear;
	PROCEDURE Play (id: INTEGER);
	PROCEDURE SoundIdle;
	PROCEDURE Hush;
	PROCEDURE SetTune (tune: INTEGER);
	PROCEDURE StopMusic;
	PROCEDURE DrawIn (w: WindowPtr);
	PROCEDURE Ink (which: INTEGER);
	PROCEDURE Zoom (small, big: Rect; opening: BOOLEAN);
	FUNCTION ReadPrefs (p: Ptr; size: LONGINT): BOOLEAN;
	FUNCTION WritePrefs (p: Ptr; size: LONGINT): BOOLEAN;

IMPLEMENTATION

	CONST
		kPrefsName = 'Iconogram Preferences';
		kAhead = 2;
		kMaxTune = 64;
		kPlain = $2B7745D1;		{ 11127 Hz }
		kFast = $30E66EAB;
		kFedUp = 10;		{ 100 or so of these & System 6 bombs }
		gestaltMixesSound = 11;		{ Sound Mgr 3, not in my headers }

	TYPE
		TuneRec = RECORD
				count: INTEGER;
				bar: ARRAY [1..kMaxTune] OF INTEGER;
			END;
		TunePtr = ^TuneRec;
		TuneHandle = ^TunePtr;
		LongPtr = ^LONGINT;
		SoundPtr = ^SoundHeader;

	VAR
		gChan: SndChannelPtr;
		gHasSound: BOOLEAN;
		gRefused: INTEGER;
		gHow: LONGINT;
		gSoundEnd: LONGINT;

		gMusic: SndChannelPtr;
		gMixes: BOOLEAN;
		gTune: INTEGER;
		gTuneData: TuneHandle;
		gNextBar: INTEGER;
		gQueued: INTEGER;
		gBars: ARRAY [1..kAhead] OF Handle;
		gBarsDone: LONGINT;
		gBarsSeen: LONGINT;

	FUNCTION HasTrap (trap: INTEGER): BOOLEAN;
	BEGIN
		HasTrap := NGetTrapAddress(trap, ToolTrap) <> NGetTrapAddress(_Unimplemented, ToolTrap);
	END;

	PROCEDURE InitGear;
		VAR
			world: SysEnvRec;
			answer: LONGINT;
	BEGIN
		gChan := NIL;
		gMusic := NIL;
		gTune := kNoTune;
		gTuneData := NIL;
		gQueued := 0;
		gMusicOn := TRUE;
		gHurry := FALSE;
		answer := 0;
		gMixes := (Gestalt(gestaltSoundAttr, answer) = noErr) & BTST(answer, gestaltMixesSound);
		{ the old Sound Mgr says no if it has to interpolate, & leaks in the system heap every time }
		gHow := initNoInterp;
		IF gMixes THEN
			gHow := 0;
		gRefused := 0;
		gSoundEnd := 0;
		gSoundOn := TRUE;
		gColor := FALSE;
		gHasSound := HasTrap(_SndNewChannel);
		gHasWNE := HasTrap(_WaitNextEvent);
		gHasColorQD := FALSE;
		IF SysEnvirons(1, world) = noErr THEN
			gHasColorQD := world.hasColorQD;
	END;

	PROCEDURE Hush;
		VAR
			err: OSErr;
	BEGIN
		IF gChan <> NIL THEN
			err := SndDisposeChannel(gChan, TRUE);
		gChan := NIL;
		gSoundEnd := 0;
	END;

	{ INTERRUPT TIME!! no Toolbox, no globals }
	PROCEDURE BarDone (chan: SndChannelPtr; VAR cmd: SndCommand);
		VAR
			count: LongPtr;
	BEGIN
		count := LongPtr(cmd.param2);
		count^ := count^ + 1;
	END;

	PROCEDURE DropBar;
		VAR
			i: INTEGER;
			again: BOOLEAN;
	BEGIN
		again := FALSE;
		FOR i := 2 TO gQueued DO
			IF gBars[i] = gBars[1] THEN
				again := TRUE;		{ same bar can be in there twice }
		IF NOT again THEN
			BEGIN
				HUnlock(gBars[1]);
				HPurge(gBars[1]);
			END;
		FOR i := 2 TO gQueued DO
			gBars[i - 1] := gBars[i];
		gQueued := gQueued - 1;
	END;

	PROCEDURE StopMusic;
		VAR
			err: OSErr;
	BEGIN
		IF gMusic <> NIL THEN
			err := SndDisposeChannel(gMusic, TRUE);
		gMusic := NIL;
		WHILE gQueued > 0 DO
			DropBar;
	END;

	PROCEDURE SetTune (tune: INTEGER);
	BEGIN
		IF tune <> gTune THEN
			BEGIN
				StopMusic;
				gTune := tune;
				gNextBar := 1;
				gTuneData := NIL;
				IF tune <> kNoTune THEN
					gTuneData := TuneHandle(GetResource('TUNE', tune));
			END;
	END;

	PROCEDURE SendMusic (what: INTEGER; param2: LONGINT);
		VAR
			cmd: SndCommand;
			err: OSErr;
	BEGIN
		cmd.cmd := what;
		cmd.param1 := 0;
		cmd.param2 := param2;
		err := SndDoCommand(gMusic, cmd, TRUE);
	END;

	PROCEDURE MusicIdle;
		VAR
			h: Handle;
			more: BOOLEAN;
	BEGIN
		IF gHasSound & gMusicOn & (gRefused < kFedUp) & (gTuneData <> NIL) & (gMixes | (gChan = NIL)) THEN
			BEGIN
				IF gMusic = NIL THEN
					BEGIN
						gBarsDone := 0;
						gBarsSeen := 0;
						IF SndNewChannel(gMusic, sampledSynth, gHow, @BarDone) <> noErr THEN
							BEGIN
								gMusic := NIL;
								gTuneData := NIL;		{ dont ask again until the next tune!! }
								gRefused := gRefused + 1;
							END;
					END;
				WHILE (gBarsSeen < gBarsDone) & (gQueued > 0) DO
					BEGIN
						gBarsSeen := gBarsSeen + 1;
						DropBar;
					END;
				more := gMusic <> NIL;
				WHILE more & (gQueued < kAhead) DO
					BEGIN
						h := GetResource('BAR ', gTuneData^^.bar[gNextBar]);
						more := h <> NIL;		{ no memory. try again next time around }
						IF more THEN
							BEGIN
								HNoPurge(h);
								IF (gQueued = 0) | (gBars[1] <> h) THEN
									BEGIN
										MoveHHi(h);
										HLock(h);
									END;
								gQueued := gQueued + 1;
								gBars[gQueued] := h;
								SoundPtr(h^)^.sampleRate := kPlain;
								IF gHurry THEN
									SoundPtr(h^)^.sampleRate := kFast;
								SendMusic(bufferCmd, ORD4(h^));
								SendMusic(callBackCmd, ORD4(@gBarsDone));
								gNextBar := gNextBar MOD gTuneData^^.count + 1;
							END;
					END;
			END;
	END;

	PROCEDURE Play (id: INTEGER);
		VAR
			h: Handle;
			err: OSErr;
	BEGIN
		Hush;
		IF gSoundOn & (gMusic <> NIL) & NOT gMixes THEN
			BEGIN
				{ old Sound Mgr only does one at a time, clicks arent worth stopping the music for }
				IF (id <= kSndErase) | (id = kSndChosen) THEN
					EXIT(Play);
				StopMusic;
			END;
		IF gHasSound & gSoundOn & (gRefused < kFedUp) THEN
			BEGIN
				h := GetResource('snd ', id);
				IF h <> NIL THEN
					BEGIN
						HNoPurge(h);
						MoveHHi(h);
						HLock(h);
						err := SndNewChannel(gChan, 0, 0, NIL);		{ 0 because the snd says which synth }
						IF err <> noErr THEN
							gChan := NIL
						ELSE
							BEGIN
								err := SndPlay(gChan, h, TRUE);
								gSoundEnd := TickCount + GetHandleSize(h) * 60 DIV 11127 + 6;
								IF err <> noErr THEN
									Hush;
							END;
						IF err <> noErr THEN
							gRefused := gRefused + 1;
					END;
			END;
	END;

	PROCEDURE SoundIdle;
	BEGIN
		IF gChan <> NIL THEN
			IF TickCount > gSoundEnd THEN
				Hush;
		MusicIdle;
	END;

	PROCEDURE DrawIn (w: WindowPtr);
		VAR
			r: Rect;
			device: GDHandle;
			map: PixMapHandle;
	BEGIN
		SetPort(w);
		gColor := FALSE;
		IF gHasColorQD THEN
			BEGIN
				r := w^.portRect;
				LocalToGlobal(r.topLeft);
				LocalToGlobal(r.botRight);
				device := GetMaxDevice(r);
				IF device <> NIL THEN
					BEGIN
						map := device^^.gdPMap;
						gColor := map^^.pixelSize >= 4;
					END;
			END;
	END;

	{ Please make sure everything still works in black and white! Steve only has a Classic at home! }
	PROCEDURE Ink (which: INTEGER);
		VAR
			c: RGBColor;
			shade: LONGINT;
	BEGIN
		PenPat(black);
		IF gColor THEN
			BEGIN
				CASE which OF
					kInkLine:
						shade := $AAAA;
					kInkPale:
						shade := $EEEE;
					kInkTint:
						shade := $CCCC;
					kInkDim:
						shade := $8888;
					kInkDesk:
						shade := $CCCC;
					OTHERWISE
						shade := 0;
				END;
				c.red := LoWrd(shade);
				c.green := c.red;
				c.blue := c.red;
				IF which = kInkTint THEN
					c.blue := -1;		{ Same blue as the System 7 window frames. }
				RGBForeColor(c);
			END
		ELSE
			CASE which OF
				kInkLine, kInkDesk:
					PenPat(gray);
				kInkPale, kInkTint:
					PenPat(white);
				OTHERWISE
					;
			END;
	END;

	PROCEDURE Zoom (small, big: Rect; opening: BOOLEAN);
		CONST
			kSteps = 12;
		VAR
			old, screen: GrafPtr;
			i, n: INTEGER;
			r: Rect;
			until1: LONGINT;

		PROCEDURE Frame (i: INTEGER);
		BEGIN
			IF NOT opening THEN
				i := kSteps - i;
			r.left := small.left + (big.left - small.left) * i DIV kSteps;
			r.top := small.top + (big.top - small.top) * i DIV kSteps;
			r.right := small.right + (big.right - small.right) * i DIV kSteps;
			r.bottom := small.bottom + (big.bottom - small.bottom) * i DIV kSteps;
			FrameRect(r);
		END;

	BEGIN
		GetPort(old);
		GetWMgrPort(screen);
		SetPort(screen);
		PenNormal;
		PenPat(gray);
		PenMode(notPatXor);
		FOR n := 0 TO kSteps + 3 DO
			BEGIN
				until1 := TickCount + 1;
				IF n <= kSteps THEN
					Frame(n);
				IF n >= 3 THEN
					Frame(n - 3);
				WHILE TickCount < until1 DO
					;
			END;
		PenNormal;
		SetPort(old);
	END;

	{ no Preferences folder in System 6 }
	FUNCTION FindPlace (VAR vol: INTEGER; VAR dir: LONGINT): BOOLEAN;
		VAR
			err: OSErr;
			answer: LONGINT;
			world: SysEnvRec;
	BEGIN
		FindPlace := FALSE;
		dir := 0;
		answer := 0;
		err := Gestalt(gestaltFindFolderAttr, answer);
		IF (err = noErr) & BTST(answer, gestaltFindFolderPresent) THEN
			FindPlace := FindFolder(kOnSystemDisk, kPreferencesFolderType, kCreateFolder, vol, dir) = noErr
		ELSE IF SysEnvirons(1, world) = noErr THEN
			BEGIN
				vol := world.sysVRefNum;
				FindPlace := TRUE;
			END;
	END;

	FUNCTION ReadPrefs (p: Ptr; size: LONGINT): BOOLEAN;
		VAR
			vol, ref: INTEGER;
			dir, count, length: LONGINT;
			err: OSErr;
	BEGIN
		ReadPrefs := FALSE;
		IF FindPlace(vol, dir) THEN
			IF HOpen(vol, dir, kPrefsName, fsRdPerm, ref) = noErr THEN
				BEGIN
					count := size;
					err := GetEOF(ref, length);
					IF (err = noErr) & (length = size) THEN
						ReadPrefs := (FSRead(ref, count, p) = noErr) & (count = size);
					err := FSClose(ref);
				END;
	END;

	FUNCTION WritePrefs (p: Ptr; size: LONGINT): BOOLEAN;
		VAR
			vol, ref: INTEGER;
			dir, count: LONGINT;
			err: OSErr;
	BEGIN
		WritePrefs := FALSE;
		IF FindPlace(vol, dir) THEN
			BEGIN
				err := HCreate(vol, dir, kPrefsName, 'IcGm', 'pref');
				IF HOpen(vol, dir, kPrefsName, fsRdWrPerm, ref) = noErr THEN
					BEGIN
						count := size;
						err := FSWrite(ref, count, p);
						IF err = noErr THEN
							err := SetEOF(ref, size);
						WritePrefs := err = noErr;
						err := FSClose(ref);
						err := FlushVol(NIL, vol);
					END;
			END;
	END;

END.
