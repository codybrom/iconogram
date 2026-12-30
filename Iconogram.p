{ Iconogram
  Pushpin Software, 1996 }

PROGRAM Iconogram;

	USES
		Types, Memory, Quickdraw, Fonts, Events, Windows, Menus, TextEdit, Dialogs, Controls, Desk, Resources, ToolUtils, OSUtils,
			OSEvents, Errors, Scrap, SegLoad, Packages, Rules, Gear;

	CONST
		mApple = 128;
		mFile = 129;
		mEdit = 130;
		mPuzzle = 131;
		iAbout = 1;
		iHow = 2;
		iOpen = 1;
		iClose = 2;
		iQuit = 4;
		iCopy = 4;
		iStartOver = 1;
		iTrial = 3;
		iSound = 4;
		iMusic = 5;
		iFolders = 6;		{ level 1 is the NEXT item }
		iReset = 17;

		kAboutAlert = 128;
		kHowAlert = 129;
		kTimeUpAlert = 130;
		kNoSaveAlert = 131;
		kStartOverAlert = 132;
		kFatalAlert = 133;
		kExtraHintAlert = 134;
		kPutAwayAlert = 135;
		kResetAlert = 136;

		kFirstPuzzle = 128;
		kPuzzles = 162;
		kFolders = 9;
		kEach = 18;

		kWide = 488;		{ has to fit on a Classic }
		kTall = 296;
		kMostWide = 552;		{ Gordo says any bigger looks silly }
		kMostTall = 376;

		kTitleWide = 160;
		kTabsAcross = 5;
		kCreditsTab = 10;
		kTabTop = 6;
		kTabTall = 20;
		kTabWide = 90;
		kHeadTall = 46;
		kFootTop = 264;
		kSlotWide = 80;
		kSlotTall = 71;
		kAcross = 6;
		kEyeH = 80;
		kEyeV = 113;

		kPanelWide = 104;
		kHostH = 20;
		kHostV = 10;
		kClockV = 83;
		kTrueH = 36;
		kTrueV = 183;

		kCalm = 0;
		kOuch = 1;
		kWorried = 2;
		kGlad = 3;
		kDead = 4;

		kPlaying = 0;
		kFinished = 1;

		kMinutes = 30;
		kPrefsVersion = 6;		{ bump this if Prefs changes! }

	TYPE
		Score = RECORD
				times, first, best: INTEGER;		{ seconds, penalties included }
				firstHint, bestHint: BOOLEAN;
			END;
		Prefs = RECORD
				version, folder: INTEGER;
				trial, sound, music: BOOLEAN;
				chosen: ARRAY [1..kFolders] OF INTEGER;
				score: ARRAY [1..kPuzzles] OF Score;
				keptNumber: INTEGER;
				kept: KeptBoard;
			END;
		PrefsPtr = ^Prefs;

	VAR
		gDone, gAway, gStayed: BOOLEAN;
		gToldNoSave: BOOLEAN;
		gPrefs: PrefsPtr;
		gFolderWindow, gBoardWindow: WindowPtr;
		gButtons: ARRAY [1..4] OF ControlHandle;
		gTitle: BOOLEAN;
		gCredits: BOOLEAN;
		gFaces: ARRAY [kCalm..kDead] OF Handle;
		gLogo: ARRAY [0..11] OF PACKED ARRAY [0..95] OF BOOLEAN;
		gLogoWide: INTEGER;
		gEyeH, gEyeV: INTEGER;
		gFrom: INTEGER;

		gPuzzle: PuzzleRec;
		gNumber: INTEGER;
		gName: Str255;
		gState: INTEGER;
		gCell, gLine, gSlot: INTEGER;
		gBoardWide, gBoardTall: INTEGER;
		gDeep, gAcross: INTEGER;
		gGridH, gGridV: INTEGER;
		gOverH, gOverV: INTEGER;
		gKeys: BOOLEAN;
		gKeyPoint: Point;
		gKeyStroke: BOOLEAN;
		gKeyFrom, gKeyInto: INTEGER;
		gRowDim, gColDim: ARRAY [0..kMost] OF BOOLEAN;
		gTool, gShownTool: INTEGER;
		gMood, gLookH, gLookV: INTEGER;
		gMoodEnds: LONGINT;
		gNextSecond: LONGINT;
		gHint: ControlHandle;
		gLast: Point;
		gPencil, gCross: CursHandle;
		gDigits: ARRAY [1..2] OF Handle;
		gNote: CursHandle;

	PROCEDURE Pause (ticks: LONGINT);
		VAR
			until1: LONGINT;
	BEGIN
		until1 := TickCount + ticks;
		WHILE TickCount < until1 DO
			SoundIdle;
	END;

	PROCEDURE UseFont (font, size: INTEGER);
	BEGIN
		TextFont(font);
		TextSize(size);
		TextFace([]);
		TextMode(srcOr);
	END;

	PROCEDURE Centered (s: Str255; h, v: INTEGER);
	BEGIN
		MoveTo(h - StringWidth(s) DIV 2, v);
		DrawString(s);
	END;

	PROCEDURE ClockText (seconds: INTEGER; VAR s: Str255);
		VAR
			t: Str255;
	BEGIN
		NumToString(seconds DIV 60, s);
		NumToString(seconds MOD 60, t);
		IF LENGTH(t) < 2 THEN
			t := CONCAT('0', t);
		s := CONCAT(s, ':', t);
	END;

	FUNCTION PuzzleHere (n: INTEGER; VAR p: PuzzleRec; VAR name: Str255): BOOLEAN;
		VAR
			h: Handle;
			id: INTEGER;
			kind: ResType;
	BEGIN
		h := GetResource('PICR', kFirstPuzzle - 1 + n);
		PuzzleHere := h <> NIL;
		IF h <> NIL THEN
			BEGIN
				BlockMove(h^, @p, SIZEOF(PuzzleRec));
				GetResInfo(h, id, kind, name);
			END;
	END;

	PROCEDURE NameFor (n: INTEGER; VAR s: Str255);
	BEGIN
		NumToString(n - gFrom, s);
		s := CONCAT('Untitled ', s);
	END;

	PROCEDURE DrawBits32 (VAR p: Bits32; r: Rect; mode: INTEGER);
		VAR
			bits: BitMap;
	BEGIN
		bits.baseAddr := @p;
		bits.rowBytes := 4;
		SetRect(bits.bounds, 0, 0, 32, 32);
		CopyBits(bits, thePort^.portBits, bits.bounds, r, mode, NIL);
	END;

	PROCEDURE DrawCursorPicture (c: CursHandle; h, v: INTEGER; mode: INTEGER);
		VAR
			bits: BitMap;
			copy: Bits16;
			r: Rect;
	BEGIN
		copy := c^^.data;
		bits.baseAddr := @copy;
		bits.rowBytes := 2;
		SetRect(bits.bounds, 0, 0, 16, 16);
		SetRect(r, h, v, h + 16, v + 16);
		CopyBits(bits, thePort^.portBits, bits.bounds, r, mode, NIL);
	END;

	PROCEDURE SavePrefs;
		VAR
			hit: INTEGER;
	BEGIN
		gPrefs^.sound := gSoundOn;
		gPrefs^.music := gMusicOn;
		IF NOT WritePrefs(Ptr(gPrefs), SIZEOF(Prefs)) THEN
			IF NOT gToldNoSave THEN
				BEGIN
					gToldNoSave := TRUE;
					InitCursor;
					hit := CautionAlert(kNoSaveAlert, NIL);
				END;
	END;

	{ keeps the music going during alerts. have to handle return & enter ourselves }
	FUNCTION AlertIdle (d: DialogPtr; VAR e: EventRecord; VAR item: INTEGER): BOOLEAN;
		VAR
			c: INTEGER;
	BEGIN
		SoundIdle;
		AlertIdle := FALSE;
		IF e.what = keyDown THEN
			BEGIN
				c := BAND(e.message, charCodeMask);
				IF (c = 3) | (c = 13) THEN
					BEGIN
						item := DialogPeek(d)^.aDefItem;
						AlertIdle := TRUE;
					END;
			END;
	END;

	PROCEDURE NoteRect (w: WindowPtr; VAR r: Rect);
	BEGIN
		IF w = gBoardWindow THEN
			SetRect(r, 43, gBoardTall - 27, 61, gBoardTall - 9)
		ELSE
			SetRect(r, kWide - 25, kTall - 25, kWide - 7, kTall - 7);
	END;

	PROCEDURE DrawNote (w: WindowPtr);
		VAR
			r: Rect;
	BEGIN
		PenNormal;
		NoteRect(w, r);
		EraseRect(r);
		FrameRoundRect(r, 6, 6);
		DrawCursorPicture(gNote, r.left + 1, r.top + 1, srcOr);
		IF NOT gMusicOn THEN
			BEGIN
				InsetRect(r, 3, 3);
				{ White edge, so you can see the slash on top of the note. }
				PenSize(3, 1);
				PenMode(patBic);
				MoveTo(r.left, r.bottom - 1);
				LineTo(r.right - 3, r.top);
				PenNormal;
				MoveTo(r.left + 1, r.bottom - 1);
				LineTo(r.right - 2, r.top);
			END;
	END;

	PROCEDURE SetMusic (on: BOOLEAN);
	BEGIN
		gMusicOn := on;
		IF NOT on THEN
			StopMusic;
		DrawIn(gFolderWindow);
		DrawNote(gFolderWindow);
		IF gNumber > 0 THEN
			BEGIN
				DrawIn(gBoardWindow);
				DrawNote(gBoardWindow);
			END;
	END;

	FUNCTION PressNote (w: WindowPtr; p: Point): BOOLEAN;
		VAR
			r: Rect;
			was, now: BOOLEAN;
	BEGIN
		NoteRect(w, r);
		PressNote := PtInRect(p, r);
		IF PtInRect(p, r) THEN
			BEGIN
				was := FALSE;
				REPEAT
					SoundIdle;
					now := PtInRect(p, r);
					IF now <> was THEN
						InvertRoundRect(r, 6, 6);
					was := now;
					GetMouse(p);
				UNTIL NOT StillDown;
				IF was THEN
					SetMusic(NOT gMusicOn);
			END;
	END;

	PROCEDURE SlotRect (i: INTEGER; VAR r: Rect);
	BEGIN
		r.left := (i - 1) MOD kAcross * kSlotWide + 7;
		r.top := kHeadTall + 5 + (i - 1) DIV kAcross * kSlotTall;
		r.right := r.left + kSlotWide - 6;
		r.bottom := r.top + kSlotTall - 6;
	END;

	PROCEDURE IconRect (i: INTEGER; VAR r: Rect);
	BEGIN
		SlotRect(i, r);
		r.left := r.left + (kSlotWide - 38) DIV 2;
		r.top := r.top + 6;
		r.right := r.left + 32;
		r.bottom := r.top + 32;
	END;

	PROCEDURE DrawUntitled (r: Rect; begun: BOOLEAN);
	BEGIN
		MoveTo(r.left + 4, r.top);
		LineTo(r.left + 21, r.top);
		LineTo(r.left + 27, r.top + 6);
		LineTo(r.left + 27, r.top + 31);
		LineTo(r.left + 4, r.top + 31);
		LineTo(r.left + 4, r.top);
		MoveTo(r.left + 21, r.top + 1);
		LineTo(r.left + 21, r.top + 6);
		LineTo(r.left + 26, r.top + 6);
		IF begun THEN
			DrawCursorPicture(gPencil, r.left + 7, r.top + 10, srcOr)
		ELSE
			BEGIN
				UseFont(systemFont, 12);
				MoveTo(r.left + 12, r.top + 23);
				DrawChar('?');
			END;
	END;

	PROCEDURE DrawSlot (i: INTEGER; pressed: BOOLEAN);
		VAR
			r, icon, inside: Rect;
			p: PuzzleRec;
			name: Str255;
			n, middle, j: INTEGER;
	BEGIN
		n := gFrom + i;
		PenNormal;
		SlotRect(i, r);
		IconRect(i, icon);
		inside := r;
		InsetRect(inside, -2, -2);
		EraseRect(inside);
		FrameRoundRect(r, 10, 10);
		MoveTo(r.left + 5, r.bottom);
		LineTo(r.right - 4, r.bottom);
		MoveTo(r.right, r.top + 5);
		LineTo(r.right, r.bottom - 4);
		IF i = gPrefs^.chosen[gPrefs^.folder] THEN
			BEGIN
				PenSize(2, 2);
				FrameRoundRect(r, 10, 10);
				PenNormal;
			END;
		middle := (r.left + r.right) DIV 2;
		IF PuzzleHere(n, p, name) THEN
			BEGIN
				IF gPrefs^.score[n].times > 0 THEN
					DrawBits32(p.art, icon, srcOr)
				ELSE
					BEGIN
						NameFor(n, name);
						DrawUntitled(icon, n = gPrefs^.keptNumber);
					END;
				UseFont(geneva, 9);
				IF StringWidth(name) <= r.right - r.left - 6 THEN
					Centered(name, middle, r.top + 54)
				ELSE
					BEGIN
						j := LENGTH(name);
						{ Little Treble Clef doesnt fit on one line }
						WHILE (j > 1) & (name[j] <> ' ') DO
							j := j - 1;
						Centered(COPY(name, 1, j - 1), middle, r.top + 50);
						Centered(COPY(name, j + 1, LENGTH(name) - j), middle, r.top + 61);
					END;
			END;
		IF pressed THEN
			BEGIN
				InsetRect(r, 2, 2);
				InvertRoundRect(r, 8, 8);
			END;
	END;

	FUNCTION OpenTab: INTEGER;
	BEGIN
		OpenTab := gPrefs^.folder;
		IF gCredits THEN
			OpenTab := kCreditsTab;
	END;

	PROCEDURE TabRect (f: INTEGER; VAR r: Rect);
	BEGIN
		SetRect(r, 0, 0, kTabWide, kTabTall + 1);
		OffsetRect(r, 11 + (f - 1) MOD kTabsAcross * (kTabWide + 4), kTabTop + (f - 1) DIV kTabsAcross * kTabTall);
	END;

	PROCEDURE FolderName (f: INTEGER; VAR s: Str255);
	BEGIN
		s := 'Credits';
		IF f <> kCreditsTab THEN
			GetItem(GetMHandle(mPuzzle), iFolders + f, s);
	END;

	{ Terry, please don't swap the rows when somebody clicks the back one. It makes me dizzy. }
	PROCEDURE DrawTabs;
		VAR
			r: Rect;
			f, row, edge: INTEGER;

		PROCEDURE DrawTab (f: INTEGER);
			VAR
				tab: PolyHandle;
				s: Str255;
		BEGIN
			TabRect(f, r);
			tab := OpenPoly;
			MoveTo(r.left, r.bottom - 1);
			LineTo(r.left, r.top + 5);
			LineTo(r.left + 5, r.top);
			LineTo(r.right - 6, r.top);
			LineTo(r.right - 1, r.top + 5);
			LineTo(r.right - 1, r.bottom - 1);
			LineTo(r.left, r.bottom - 1);
			ClosePoly;
			ErasePoly(tab);
			IF f <> OpenTab THEN
				BEGIN
					Ink(kInkPale);
					PaintPoly(tab);
					Ink(kInkBlack);
				END;
			FramePoly(tab);
			KillPoly(tab);
			FolderName(f, s);
			Centered(s, (r.left + r.right) DIV 2, r.bottom - 6);
		END;

	BEGIN
		PenNormal;
		SetRect(r, 0, 0, kWide, kHeadTall);
		Ink(kInkDesk);
		PaintRect(r);
		Ink(kInkBlack);
		UseFont(systemFont, 12);
		FOR row := 0 TO 1 DO
			BEGIN
				edge := kTabTop + (row + 1) * kTabTall;
				FOR f := row * kTabsAcross + 1 TO (row + 1) * kTabsAcross DO
					DrawTab(f);
				IF row = 0 THEN
					BEGIN
						SetRect(r, 0, edge, kWide, kHeadTall);
						EraseRect(r);
						IF OpenTab > kTabsAcross THEN
							BEGIN
								Ink(kInkPale);
								PaintRect(r);
								Ink(kInkBlack);
							END;
					END;
				MoveTo(0, edge);
				Line(kWide, 0);
				IF (OpenTab - 1) DIV kTabsAcross = row THEN
					BEGIN
						TabRect(OpenTab, r);
						PenMode(patBic);
						MoveTo(r.left + 1, edge);
						LineTo(r.right - 2, edge);
						PenMode(patCopy);
						PenSize(2, 2);
						MoveTo(r.left, edge - 1);
						LineTo(r.left, r.top + 5);
						LineTo(r.left + 5, r.top);
						LineTo(r.right - 7, r.top);
						LineTo(r.right - 2, r.top + 5);
						LineTo(r.right - 2, edge - 1);
						PenNormal;
					END;
			END;
	END;

	PROCEDURE DrawFoot;
		VAR
			r: Rect;
			s, t, name: Str255;
			n, i, done: INTEGER;
			p: PuzzleRec;
	BEGIN
		PenNormal;
		SetRect(r, 0, kFootTop, kWide, kTall);
		EraseRect(r);
		MoveTo(0, kFootTop);
		Line(kWide, 0);
		n := gFrom + gPrefs^.chosen[gPrefs^.folder];
		UseFont(geneva, 9);
		WITH gPrefs^.score[n] DO
			IF n = gPrefs^.keptNumber THEN
				BEGIN
					ClockText(gPrefs^.kept.seconds, t);
					IF gPrefs^.kept.free THEN
						s := CONCAT('Put away: ', t, ' so far.')
					ELSE
						s := CONCAT('Put away: ', t, ' left.');
				END
			ELSE IF times = 0 THEN
				s := 'Not solved yet.'
			ELSE
				BEGIN
					ClockText(first, t);
					s := CONCAT('First time: ', t);
					IF firstHint THEN
						s := CONCAT(s, ' with a hint');
					ClockText(best, t);
					s := CONCAT(s, '     Best: ', t);
					IF bestHint THEN
						s := CONCAT(s, ' with a hint');
					NumToString(times, t);
					s := CONCAT(s, '     Solved: ', t);
				END;
		MoveTo(12, kFootTop + 20);
		DrawString(s);
		done := 0;
		FOR i := gFrom + 1 TO gFrom + kEach DO
			IF gPrefs^.score[i].times > 0 THEN
				done := done + 1;
		NumToString(done, s);
		NumToString(kEach, t);
		s := CONCAT(s, ' of ', t, ' solved');
		MoveTo(kWide - 34 - StringWidth(s), kFootTop + 20);
		DrawString(s);
		DrawNote(gFolderWindow);
	END;

	PROCEDURE RingButton (c: ControlHandle; w: WindowPtr);
		VAR
			r: Rect;
	BEGIN
		r := c^^.contrlRect;
		InsetRect(r, -4, -4);
		PenNormal;
		PenSize(3, 3);
		IF w <> FrontWindow THEN
			PenPat(gray);
		FrameRoundRect(r, 16, 16);
		PenNormal;
	END;

	PROCEDURE FatSquare (h, v, size: INTEGER);
		VAR
			r: Rect;
	BEGIN
		SetRect(r, h, v, h + size, v + size);
		PaintRect(r);
	END;

	{ draw it offscreen in Chicago & read the pixels back. saves a PICT }
	PROCEDURE MakeLogo;
		VAR
			old: GrafPtr;
			port: GrafPort;
			bits: BitMap;
			store: ARRAY [0..95] OF INTEGER;
			h, v: INTEGER;
	BEGIN
		GetPort(old);
		OpenPort(@port);
		bits.baseAddr := @store;
		bits.rowBytes := 12;
		SetRect(bits.bounds, 0, 0, 96, 16);
		SetPortBits(bits);
		PortSize(96, 16);
		RectRgn(port.visRgn, bits.bounds);
		ClipRect(bits.bounds);
		EraseRect(bits.bounds);
		UseFont(systemFont, 12);
		gLogoWide := StringWidth('Iconogram');
		MoveTo(0, 9);
		DrawString('Iconogram');
		FOR v := 0 TO 11 DO
			FOR h := 0 TO 95 DO
				gLogo[v][h] := GetPixel(h, v);
		ClosePort(@port);
		SetPort(old);
	END;

	PROCEDURE DrawLogo;
		VAR
			h, v, left: INTEGER;
	BEGIN
		left := kTitleWide + (kWide - kTitleWide - gLogoWide * 4) DIV 2;
		FOR v := 0 TO 11 DO
			FOR h := 0 TO gLogoWide - 1 DO
				IF gLogo[v][h] THEN
					FatSquare(left + h * 4, 34 + v * 4, 4);
	END;

	PROCEDURE DrawEyes;
		VAR
			r: Rect;
			i: INTEGER;
	BEGIN
		PenNormal;
		FOR i := 0 TO 1 DO
			BEGIN
				SetRect(r, 53 + i * 35, 103, 72 + i * 35, 123);
				EraseRect(r);
				SetRect(r, 60 + i * 35, 108, 65 + i * 35, 118);
				OffsetRect(r, gEyeH, gEyeV);
				PaintRect(r);
			END;
	END;

	PROCEDURE LookAt (p: Point);
		VAR
			h, v: INTEGER;

		FUNCTION Turn (far, most: INTEGER): INTEGER;
		BEGIN
			far := far DIV 12;
			IF far > most THEN
				far := most
			ELSE IF far < -most THEN
				far := -most;
			Turn := far;
		END;

	BEGIN
		{ 7 and 5 is as far as they go before they fall off his face }
		h := Turn(p.h - kEyeH, 7);
		v := Turn(p.v - kEyeV, 5);
		IF (h <> gEyeH) | (v <> gEyeV) THEN
			BEGIN
				gEyeH := h;
				gEyeV := v;
				DrawEyes;
			END;
	END;

	PROCEDURE DrawTitle;
		VAR
			h, v, i: INTEGER;
			face: Bits32;
			r, small, big: Rect;
	BEGIN
		PenNormal;
		SetRect(r, 0, 0, kTitleWide, kTall);
		Ink(kInkDesk);
		PaintRect(r);
		Ink(kInkBlack);
		MoveTo(kTitleWide, 0);
		Line(0, kTall);
		BlockMove(gFaces[kCalm]^, @face, SIZEOF(face));
		SetRect(small, 0, 0, 32, 32);
		SetRect(big, 0, 68, 160, 228);
		SetRect(r, 5, 1, 27, 27);
		FOR i := 1 TO 2 DO
			BEGIN
				MapRect(r, small, big);
				EraseRect(r);
				SetRect(r, 6, 26, 26, 31);
			END;
		FOR v := 0 TO kMost DO
			FOR h := 0 TO kMost DO
				IF InPicture(face, h, v) THEN
					FatSquare(h * 5, 68 + v * 5, 5);
		DrawEyes;
		DrawLogo;
		DrawNote(gFolderWindow);
	END;

	{ change the About box too if you change this }
	PROCEDURE DrawCredits;
		VAR
			r: Rect;
			face: Bits32;

		PROCEDURE Person (name, work: Str255; h: INTEGER);
		BEGIN
			UseFont(systemFont, 12);
			Centered(name, h, 172);
			UseFont(geneva, 9);
			Centered(work, h, 186);
		END;

	BEGIN
		BlockMove(gFaces[kGlad]^, @face, SIZEOF(face));
		SetRect(r, 212, 52, 276, 116);
		DrawBits32(face, r, srcCopy);
		UseFont(systemFont, 12);
		Centered('Iconogram 1.0', kWide DIV 2, 134);
		UseFont(geneva, 9);
		Centered('© 1996 Pushpin Software. All rights reserved.', kWide DIV 2, 148);
		Person('Terry', 'technical', 90);
		Person('Gordon', 'visuals', 220);
		Person('Steve (not that Steve)', 'direction', 375);		{ he insisted }
		Centered('Pictures from the icons and fonts of the Macintosh', kWide DIV 2, 209);
		Centered('Cairo and Macintosh icons by Susan Kare', kWide DIV 2, 221);
		UseFont(systemFont, 12);
		Centered('Shareware', kWide DIV 2, 246);
		UseFont(geneva, 9);
		Centered('If you like Iconogram, send $10 to:', kWide DIV 2, 260);
		Centered('Pushpin Software, 1810 W Detroit, Broken Arrow, OK 74012', kWide DIV 2, 272);
		Centered('Include a return address if you''d like news about future software', kWide DIV 2, 284);
		DrawNote(gFolderWindow);
	END;

	PROCEDURE DrawFolder;
		VAR
			i: INTEGER;
	BEGIN
		IF gTitle THEN
			BEGIN
				DrawTitle;
				DrawControls(gFolderWindow);
				RingButton(gButtons[1], gFolderWindow);
			END
		ELSE IF gCredits THEN
			BEGIN
				DrawTabs;
				DrawCredits;
			END
		ELSE
			BEGIN
				DrawTabs;
				DrawFoot;
				FOR i := 1 TO kEach DO
					DrawSlot(i, FALSE);
			END;
	END;

	PROCEDURE SetFolder (f: INTEGER);
	BEGIN
		gPrefs^.folder := f;
		gFrom := (f - 1) * kEach;
	END;

	PROCEDURE NameWindow;
	BEGIN
		IF gPrefs^.trial & NOT gTitle THEN
			SetWTitle(gFolderWindow, 'Time Trial')
		ELSE
			SetWTitle(gFolderWindow, 'Iconogram');
	END;

	PROCEDURE ShowFolder (f: INTEGER);
		VAR
			i: INTEGER;
	BEGIN
		DrawIn(gFolderWindow);
		gTitle := f = 0;
		gCredits := f = kCreditsTab;
		IF (f > 0) & NOT gCredits THEN
			SetFolder(f);
		ClipRect(gFolderWindow^.portRect);
		EraseRect(gFolderWindow^.portRect);
		FOR i := 1 TO 4 DO
			IF gTitle THEN
				BEGIN
					gButtons[i]^^.contrlVis := 255;		{ not ShowControl, it draws right away }
					IF i = 3 THEN
						HiliteControl(gButtons[i], 255 * ORD(gPrefs^.keptNumber = 0));
				END
			ELSE
				gButtons[i]^^.contrlVis := 0;
		NameWindow;
		DrawFolder;
		ValidRect(gFolderWindow^.portRect);
	END;

	PROCEDURE Choose (i: INTEGER);
		VAR
			was: INTEGER;
	BEGIN
		was := gPrefs^.chosen[gPrefs^.folder];
		IF (i <> was) & (i >= 1) & (i <= kEach) THEN
			BEGIN
				gPrefs^.chosen[gPrefs^.folder] := i;
				DrawIn(gFolderWindow);
				DrawSlot(was, FALSE);
				DrawSlot(i, FALSE);
				DrawFoot;
			END;
	END;

	FUNCTION SlotAt (p: Point): INTEGER;
		VAR
			i: INTEGER;
			r: Rect;
	BEGIN
		SlotAt := 0;
		FOR i := 1 TO kEach DO
			BEGIN
				SlotRect(i, r);
				IF PtInRect(p, r) THEN
					SlotAt := i;
			END;
	END;

	PROCEDURE DrawFace;
		VAR
			r: Rect;
			face: Bits32;
			h, v: INTEGER;
	BEGIN
		BlockMove(gFaces[gMood]^, @face, SIZEOF(face));
		{ I left the eyes out of these two so they can move. }
		IF (gMood = kCalm) | (gMood = kWorried) THEN
			FOR v := 8 + gLookV TO 9 + gLookV DO
				BEGIN
					h := 12 + gLookH;
					BSET(face[v], 31 - h);
					BSET(face[v], 31 - (h + 7));
				END;
		SetRect(r, kHostH, kHostV, kHostH + 64, kHostV + 64);
		DrawBits32(face, r, srcCopy);
	END;

	PROCEDURE SetMood (mood: INTEGER; ticks: LONGINT);
	BEGIN
		gMoodEnds := 0;
		IF ticks > 0 THEN
			gMoodEnds := TickCount + ticks;
		IF mood <> gMood THEN
			BEGIN
				gMood := mood;
				DrawFace;
			END;
	END;

	PROCEDURE DrawClock;
		VAR
			r: Rect;
			s: Str255;
	BEGIN
		PenNormal;
		SetRect(r, 22, kClockV, 82, kClockV + 18);
		EraseRect(r);
		FrameRect(r);
		ClockText(gBoard.seconds, s);
		UseFont(systemFont, 12);
		Centered(s, 52, kClockV + 13);
	END;

	PROCEDURE ToolRect (tool: INTEGER; VAR r: Rect);
	BEGIN
		SetRect(r, 24 + (tool - 1) * 27, 128, 24 + tool * 27 + 1, 153);
	END;

	PROCEDURE DrawTools;
		VAR
			r: Rect;
			tool: INTEGER;
			c: CursHandle;
	BEGIN
		PenNormal;
		FOR tool := kPencil TO kCrosser DO
			BEGIN
				ToolRect(tool, r);
				EraseRect(r);
				FrameRect(r);
				c := gPencil;
				IF tool = kCrosser THEN
					c := gCross;
				DrawCursorPicture(c, r.left + 6, r.top + 5, srcOr);
				InsetRect(r, 1, 1);
				IF tool = gShownTool THEN
					InvertRect(r);
			END;
	END;

	PROCEDURE TruePixel (h, v: INTEGER);
		VAR
			r: Rect;
	BEGIN
		SetRect(r, 0, 0, 1, 1);
		OffsetRect(r, kTrueH + gPuzzle.artH + h, kTrueV + gPuzzle.artV + v);
		IF gBoard.square[v, h] = kFilled THEN
			PaintRect(r)
		ELSE
			EraseRect(r);
	END;

	PROCEDURE DrawTrue;
		VAR
			r: Rect;
			h, v: INTEGER;
	BEGIN
		PenNormal;
		SetRect(r, kTrueH - 5, kTrueV - 5, kTrueH + 37, kTrueV + 37);
		EraseRect(r);
		FrameRect(r);
		FOR v := 0 TO gBoard.tall - 1 DO
			FOR h := 0 TO gBoard.wide - 1 DO
				IF gBoard.square[v, h] = kFilled THEN
					TruePixel(h, v);
	END;

	PROCEDURE DrawPanel;
	BEGIN
		DrawFace;
		DrawNote(gBoardWindow);
		DrawClock;
		DrawTools;
		DrawTrue;
		PenNormal;
		MoveTo(kPanelWide, 0);
		Line(0, gBoardTall);
	END;

	PROCEDURE FitBoard;
		VAR
			i: INTEGER;
			fits: BOOLEAN;
	BEGIN
		gDeep := 1;
		gAcross := 1;
		FOR i := 0 TO gBoard.wide - 1 DO
			IF gColRuns[i].count > gDeep THEN
				gDeep := gColRuns[i].count;
		FOR i := 0 TO gBoard.tall - 1 DO
			IF gRowRuns[i].count > gAcross THEN
				gAcross := gRowRuns[i].count;
		gCell := 25;
		REPEAT
			gCell := gCell - 1;
			IF gCell >= 14 THEN
				BEGIN
					gLine := 10;
					gSlot := 14;
				END
			ELSE IF gCell >= 10 THEN
				BEGIN
					gLine := 8;
					gSlot := 11;
				END
			ELSE
				BEGIN
					gLine := 6;
					gSlot := 9;
				END;
			fits := (gBoard.tall * gCell + gDeep * gLine <= gBoardTall - 4) & (gBoard.wide * gCell + gAcross * gSlot <= gBoardWide - kPanelWide - 10);
		UNTIL fits | (gCell = 6);		{ cant read anything smaller }
		gGridH := kPanelWide + (gBoardWide - kPanelWide - gBoard.wide * gCell - gAcross * gSlot) DIV 2 + gAcross * gSlot;
		gGridV := (gBoardTall - gBoard.tall * gCell - gDeep * gLine) DIV 2 + gDeep * gLine;
	END;

	PROCEDURE DrawNumber (n, h, v: INTEGER);
		VAR
			s: Str255;
			set1, w, tall, step, d: INTEGER;
			bits: BitMap;
			r: Rect;

		PROCEDURE Digit (d, h: INTEGER);
			VAR
				src, dst: Rect;
		BEGIN
			SetRect(src, d * 8, 0, d * 8 + w, tall);
			SetRect(dst, h, v, h + w, v + tall);
			CopyBits(bits, thePort^.portBits, src, dst, srcOr, NIL);
		END;

	BEGIN
		IF gCell >= 14 THEN
			BEGIN
				NumToString(n, s);
				MoveTo(h - StringWidth(s) DIV 2, v + 8);
				DrawString(s);
			END
		ELSE
			BEGIN
				set1 := 1;
				w := 3;
				tall := 5;
				IF gCell >= 10 THEN
					BEGIN
						set1 := 2;
						w := 4;
						tall := 7;
					END;
				bits.baseAddr := gDigits[set1]^;		{ locked in StartUp }
				bits.rowBytes := 10;
				SetRect(bits.bounds, 0, 0, 80, 8);
				{ There's no room for a real 1 at this size, so it's just a line. Sorry! }
				IF (n >= 10) & (n < 20) & (gCell < 8) THEN
					BEGIN
						PenNormal;
						MoveTo(h - 2, v);
						Line(0, 4);
						Digit(n MOD 10, h);
					END
				ELSE IF n >= 10 THEN
					BEGIN
						Digit(n DIV 10, h - w);
						Digit(n MOD 10, h + 1);
					END
				ELSE
					Digit(n, h - w DIV 2);
			END;
	END;

	PROCEDURE DrawStrip (column: BOOLEAN; i: INTEGER);
		VAR
			r: Rect;
			lit, done: BOOLEAN;
			j, n: INTEGER;
	BEGIN
		IF column THEN
			BEGIN
				SetRect(r, gGridH + i * gCell + 1, gGridV - gDeep * gLine, gGridH + (i + 1) * gCell, gGridV);
				lit := i = gOverH;
				done := gColDim[i];
				n := gColRuns[i].count;
			END
		ELSE
			BEGIN
				SetRect(r, gGridH - gAcross * gSlot, gGridV + i * gCell + 1, gGridH, gGridV + (i + 1) * gCell);
				lit := i = gOverV;
				done := gRowDim[i];
				n := gRowRuns[i].count;
			END;
		EraseRect(r);
		IF lit THEN
			BEGIN
				Ink(kInkTint);
				PaintRect(r);
			END
		ELSE IF ODD(i) THEN
			BEGIN
				Ink(kInkPale);
				PaintRect(r);
			END;
		Ink(kInkBlack);
		IF done & gColor THEN
			Ink(kInkDim);
		IF gCell >= 14 THEN
			UseFont(geneva, 9);
		IF column THEN
			BEGIN
				FOR j := 1 TO n DO
					DrawNumber(gColRuns[i].run[j], gGridH + i * gCell + (gCell + 1) DIV 2, gGridV - 1 - (n - j + 1) * gLine);
				IF n = 0 THEN
					DrawNumber(0, gGridH + i * gCell + (gCell + 1) DIV 2, gGridV - 1 - gLine);
			END
		ELSE
			BEGIN
				FOR j := 1 TO n DO
					DrawNumber(gRowRuns[i].run[j], gGridH - (n - j) * gSlot - gSlot DIV 2 - 2, gGridV + i * gCell + 1 + (gCell - gLine + 1)
						DIV 2);
				IF n = 0 THEN
					DrawNumber(0, gGridH - gSlot DIV 2 - 2, gGridV + i * gCell + 1 + (gCell - gLine + 1) DIV 2);
			END;
		Ink(kInkBlack);
		IF NOT gColor THEN
			BEGIN
				IF done THEN
					BEGIN
						PenPat(gray);
						PenMode(patBic);
						PaintRect(r);
						PenNormal;
					END;
				IF lit THEN
					InvertRect(r);
			END;
	END;

	PROCEDURE SquareRect (h, v: INTEGER; VAR r: Rect);
	BEGIN
		r.left := gGridH + h * gCell + 1;
		r.top := gGridV + v * gCell + 1;
		r.right := r.left + gCell - 1;
		r.bottom := r.top + gCell - 1;
	END;

	PROCEDURE DrawSquare (h, v: INTEGER);
		VAR
			r: Rect;
			gap: INTEGER;
	BEGIN
		SquareRect(h, v, r);
		CASE gBoard.square[v, h] OF
			kFilled:
				PaintRect(r);
			kEmpty:
				EraseRect(r);
			kCrossed:
				BEGIN
					EraseRect(r);
					gap := gCell DIV 5 + ORD(gCell >= 10);
					InsetRect(r, gap, gap);
					Ink(kInkDim);
					MoveTo(r.left, r.top);
					LineTo(r.right - 1, r.bottom - 1);
					MoveTo(r.right - 1, r.top);
					LineTo(r.left, r.bottom - 1);
					Ink(kInkBlack);
				END;
		END;
		IF gKeys & (h = gOverH) & (v = gOverV) THEN
			BEGIN
				SquareRect(h, v, r);
				PenMode(patXor);
				IF gCell >= 10 THEN
					PenSize(2, 2);
				FrameRect(r);
				PenNormal;
			END;
	END;

	PROCEDURE DrawLines;
		VAR
			i, pass, right, bottom: INTEGER;
			heavy: BOOLEAN;
	BEGIN
		PenNormal;
		right := gBoard.wide * gCell;
		bottom := gBoard.tall * gCell;
		FOR pass := 1 TO 2 DO		{ gray first or it cuts thru the black ones }
			BEGIN
				IF pass = 1 THEN
					Ink(kInkLine)
				ELSE
					Ink(kInkBlack);
				FOR i := 0 TO gBoard.wide DO
					BEGIN
						heavy := (i MOD 5 = 0) | (i = gBoard.wide);
						IF heavy = (pass = 2) THEN
							BEGIN
								MoveTo(gGridH + i * gCell, gGridV);
								Line(0, bottom);
							END;
					END;
				FOR i := 0 TO gBoard.tall DO
					BEGIN
						heavy := (i MOD 5 = 0) | (i = gBoard.tall);
						IF heavy = (pass = 2) THEN
							BEGIN
								MoveTo(gGridH, gGridV + i * gCell);
								Line(right, 0);
							END;
					END;
			END;
	END;

	PROCEDURE DrawGrid;
		VAR
			h, v: INTEGER;
	BEGIN
		DrawLines;
		FOR h := 0 TO gBoard.wide - 1 DO
			DrawStrip(TRUE, h);
		FOR v := 0 TO gBoard.tall - 1 DO
			DrawStrip(FALSE, v);
		FOR v := 0 TO gBoard.tall - 1 DO
			FOR h := 0 TO gBoard.wide - 1 DO
				IF gBoard.square[v, h] <> kEmpty THEN
					DrawSquare(h, v);
		IF gKeys THEN
			DrawSquare(gOverH, gOverV);
	END;

	PROCEDURE ArtRect (VAR r: Rect);
	BEGIN
		SetRect(r, 0, 0, 192, 192);
		OffsetRect(r, (kPanelWide + gBoardWide) DIV 2 - 96, 30 + (gBoardTall - kTall) DIV 2);
	END;

	PROCEDURE DrawPraise;
		VAR
			s, t: Str255;
			r: Rect;
			middle: INTEGER;
	BEGIN
		ArtRect(r);
		middle := r.left + 96;
		UseFont(systemFont, 12);
		IF gName = 'Clarus the Dogcow' THEN
			Centered('Moof!', middle, r.top - 9)		{ had to }
		ELSE
			Centered('Congratulations!', middle, r.top - 9);
		Centered(gName, middle, r.bottom + 24);
		UseFont(geneva, 9);
		WITH gPrefs^.score[gNumber] DO
			BEGIN
				ClockText(best, t);
				s := CONCAT('Best time: ', t);
			END;
		Centered(s, middle, r.bottom + 42);
	END;

	PROCEDURE FixHint;
		VAR
			want: INTEGER;
			s, was: Str255;
	BEGIN
		s := 'Free Hint';
		IF HintCost > 0 THEN
			s := 'Extra Hint';
		GetCTitle(gHint, was);
		IF s <> was THEN
			SetCTitle(gHint, s);
		want := 255;
		IF (gState = kPlaying) & CanHint THEN
			want := 0;
		IF gHint^^.contrlHilite <> want THEN
			HiliteControl(gHint, want);
	END;

	PROCEDURE DrawBoard;
		VAR
			r: Rect;
	BEGIN
		DrawPanel;
		IF gState = kFinished THEN
			BEGIN
				ArtRect(r);
				DrawBits32(gPuzzle.art, r, srcCopy);
				DrawPraise;
			END
		ELSE
			DrawGrid;
		FixHint;
		DrawControls(gBoardWindow);
	END;

	PROCEDURE CheckLines (h, v: INTEGER);
		VAR
			now: BOOLEAN;
	BEGIN
		now := ColDone(h);
		IF now <> gColDim[h] THEN
			BEGIN
				gColDim[h] := now;
				DrawStrip(TRUE, h);
			END;
		now := RowDone(v);
		IF now <> gRowDim[v] THEN
			BEGIN
				gRowDim[v] := now;
				DrawStrip(FALSE, v);
			END;
	END;

	PROCEDURE CheckAllLines;
		VAR
			i: INTEGER;
	BEGIN
		FOR i := 0 TO gBoard.wide - 1 DO
			gColDim[i] := ColDone(i);
		FOR i := 0 TO gBoard.tall - 1 DO
			gRowDim[i] := RowDone(i);
	END;

	PROCEDURE PointAt (h, v: INTEGER);
		VAR
			wasH, wasV: INTEGER;
	BEGIN
		wasH := gOverH;
		wasV := gOverV;
		gOverH := h;
		gOverV := v;
		IF h <> wasH THEN
			BEGIN
				IF wasH >= 0 THEN
					DrawStrip(TRUE, wasH);
				IF h >= 0 THEN
					DrawStrip(TRUE, h);
			END;
		IF v <> wasV THEN
			BEGIN
				IF wasV >= 0 THEN
					DrawStrip(FALSE, wasV);
				IF v >= 0 THEN
					DrawStrip(FALSE, v);
			END;
	END;

	PROCEDURE EndKeys;
		VAR
			was: BOOLEAN;
	BEGIN
		was := gKeys;
		gKeys := FALSE;
		gKeyStroke := FALSE;
		IF was THEN
			DrawSquare(gOverH, gOverV);
	END;

	FUNCTION SquareAt (p: Point; VAR h, v: INTEGER): BOOLEAN;
	BEGIN
		SquareAt := FALSE;
		h := -1;
		v := -1;
		IF (p.h > gGridH) & (p.v > gGridV) THEN
			IF (p.h < gGridH + gBoard.wide * gCell) & (p.v < gGridV + gBoard.tall * gCell) THEN
				BEGIN
					h := (p.h - gGridH) DIV gCell;
					v := (p.v - gGridV) DIV gCell;
					SquareAt := TRUE;
				END;
	END;

	PROCEDURE StartSeconds;
	BEGIN
		gNextSecond := TickCount + 60;
	END;

	PROCEDURE SetUpBoard (fresh: BOOLEAN);
	BEGIN
		gState := kPlaying;
		IF NOT fresh & (gPrefs^.keptNumber = gNumber) THEN
			ResumeBoard(gPuzzle, gPrefs^.kept)
		ELSE
			NewBoard(gPuzzle, gPrefs^.trial, kMinutes);
		gOverH := -1;
		gOverV := -1;
		gKeys := FALSE;
		gKeyStroke := FALSE;
		gMood := kCalm;
		gMoodEnds := 0;
		gLookH := 0;
		gLookV := 0;
		gShownTool := gTool;
		IF gBoard.free THEN
			HideControl(gHint)
		ELSE
			ShowControl(gHint);
		FitBoard;
		CheckAllLines;
		StartSeconds;
	END;

	PROCEDURE PlaceOf (n: INTEGER; VAR small, big: Rect);
		VAR
			old: GrafPtr;
	BEGIN
		GetPort(old);
		SetPort(gFolderWindow);
		IconRect(n - gFrom, small);
		LocalToGlobal(small.topLeft);
		LocalToGlobal(small.botRight);
		SetPort(gBoardWindow);
		big := gBoardWindow^.portRect;
		LocalToGlobal(big.topLeft);
		LocalToGlobal(big.botRight);
		SetPort(old);
	END;

	PROCEDURE RedrawBoard;
	BEGIN
		DrawIn(gBoardWindow);
		EraseRect(gBoardWindow^.portRect);
		DrawBoard;
		ValidRect(gBoardWindow^.portRect);
	END;

	PROCEDURE OpenPuzzle;
		VAR
			title: Str255;
			small, big: Rect;
			hit: INTEGER;
	BEGIN
		gNumber := gFrom + gPrefs^.chosen[gPrefs^.folder];
		IF NOT PuzzleHere(gNumber, gPuzzle, gName) THEN
			BEGIN
				gNumber := 0;
				hit := StopAlert(kFatalAlert, @AlertIdle);
			END
		ELSE
			BEGIN
				SetUpBoard(FALSE);
				NameFor(gNumber, title);
				IF gPrefs^.score[gNumber].times > 0 THEN
					title := gName;
				SetWTitle(gBoardWindow, title);
				PlaceOf(gNumber, small, big);
				Zoom(small, big, TRUE);
				SelectWindow(gBoardWindow);
				ShowWindow(gBoardWindow);
				Play(kSndBegin);
				RedrawBoard;
				StartSeconds;
			END;
	END;

	PROCEDURE ClosePuzzle;
		VAR
			small, big: Rect;
	BEGIN
		IF gNumber > 0 THEN
			BEGIN
				PlaceOf(gNumber, small, big);
				HideWindow(gBoardWindow);
				Zoom(small, big, FALSE);
				gNumber := 0;
				InitCursor;
				SelectWindow(gFolderWindow);
				SetPort(gFolderWindow);
				InvalRect(gFolderWindow^.portRect);
				SavePrefs;
			END;
	END;

	PROCEDURE Forget;
	BEGIN
		IF gPrefs^.keptNumber = gNumber THEN
			gPrefs^.keptNumber := 0;
	END;

	FUNCTION PutAway: BOOLEAN;
		VAR
			hit: INTEGER;
			title, other: Str255;
	BEGIN
		PutAway := TRUE;
		IF gNumber > 0 THEN
			BEGIN
				hit := 0;
				IF (gState <> kFinished) & gBoard.touched THEN
					BEGIN
						other := '';
						IF (gPrefs^.keptNumber > 0) & (gPrefs^.keptNumber <> gNumber) THEN
							other := ' This replaces the puzzle you saved before.';
						GetWTitle(gBoardWindow, title);
						ParamText(title, other, '', '');
						InitCursor;
						hit := CautionAlert(kPutAwayAlert, @AlertIdle);
						StartSeconds;
						IF hit = 1 THEN
							BEGIN
								KeepBoard(gPrefs^.kept);
								gPrefs^.keptNumber := gNumber;
							END
						ELSE IF hit = 3 THEN
							Forget;
					END;
				IF hit = 2 THEN
					PutAway := FALSE
				ELSE
					ClosePuzzle;
			END;
	END;

	PROCEDURE StartOver;
	BEGIN
		Forget;
		SetUpBoard(TRUE);
		RedrawBoard;
		StartSeconds;
	END;

	PROCEDURE TimeUp;
		VAR
			hit: INTEGER;
	BEGIN
		DrawIn(gBoardWindow);
		DrawClock;
		PointAt(-1, -1);
		SetMood(kDead, 0);
		SetTune(kNoTune);
		Play(kSndTimeUp);
		Pause(40);
		gBoard.touched := FALSE;		{ or it asks to save a dead puzzle }
		InitCursor;
		hit := Alert(kTimeUpAlert, @AlertIdle);
		IF hit = 1 THEN
			StartOver
		ELSE
			BEGIN
				Forget;
				ClosePuzzle;
			END;
	END;

	PROCEDURE Finish;
		VAR
			r: Rect;
			taken, h, v, dh: INTEGER;
			shape: Bits32;
			until1: LONGINT;
	BEGIN
		SetTune(kNoTune);
		DrawIn(gBoardWindow);
		PointAt(-1, -1);
		taken := gBoard.seconds;
		IF NOT gBoard.free THEN
			taken := kMinutes * 60 - taken;
		IF taken < 0 THEN
			taken := 0;
		WITH gPrefs^.score[gNumber] DO
			BEGIN
				IF times = 0 THEN
					BEGIN
						first := taken;
						firstHint := gBoard.hinted;
					END;
				IF (times = 0) | (taken < best) THEN
					BEGIN
						best := taken;
						bestHint := gBoard.hinted;
					END;
				IF times < MAXINT THEN
					times := times + 1;
			END;
		gKeys := FALSE;
		Forget;
		SetMood(kGlad, 0);
		Play(kSndSolved);
		FOR v := 0 TO gBoard.tall - 1 DO
			BEGIN
				until1 := TickCount + 3;
				SetRect(r, gGridH, gGridV + v * gCell, gGridH + gBoard.wide * gCell + 1, gGridV + (v + 1) * gCell + 1);
				EraseRect(r);
				h := 0;
				WHILE h < gBoard.wide DO
					BEGIN
						dh := 0;
						WHILE (h + dh < gBoard.wide) & InPicture(gSolution, h + dh, v) DO
							dh := dh + 1;
						IF dh > 0 THEN
							BEGIN
								SetRect(r, gGridH + h * gCell, gGridV + v * gCell, gGridH + (h + dh) * gCell, gGridV + (v + 1) * gCell);
								PaintRect(r);
							END;
						h := h + dh + 1;
					END;
				WHILE TickCount < until1 DO
					SoundIdle;
			END;
		Pause(45);
		gState := kFinished;
		SetRect(r, kPanelWide + 1, 0, gBoardWide, gBoardTall);
		EraseRect(r);
		FOR v := 0 TO kMost DO
			BEGIN
				shape[v] := 0;
				IF (v >= gPuzzle.artV) & (v < gPuzzle.artV + gPuzzle.tall) THEN
					shape[v] := BSR(gPuzzle.solution[v - gPuzzle.artV], gPuzzle.artH);
			END;
		ArtRect(r);
		{ All black first, like an icon when it's selected, and then the real one. I love this part! }
		DrawBits32(shape, r, srcCopy);
		Pause(50);
		DrawBits32(gPuzzle.art, r, srcCopy);
		DrawPraise;
		SetWTitle(gBoardWindow, gName);
		FlushEvents(mDownMask + mUpMask + keyDownMask, 0);
		SavePrefs;
	END;

	PROCEDURE RunClock;
		VAR
			was: INTEGER;
	BEGIN
		IF TickCount >= gNextSecond THEN
			BEGIN
				gNextSecond := gNextSecond + 60;
				IF TickCount > gNextSecond + 60 THEN		{ fell way behind, dont charge them for it }
					StartSeconds;
				was := PassSecond;
				DrawIn(gBoardWindow);
				DrawClock;
				IF was = kTimeUp THEN
					TimeUp
				ELSE IF was = kWarn THEN
					Play(kSndWarn);
			END;
	END;

	PROCEDURE DrawCost (minutes: INTEGER);
		VAR
			clock: Rect;
			s: Str255;
	BEGIN
		SetRect(clock, 22, kClockV, 82, kClockV + 18);
		EraseRect(clock);
		NumToString(minutes, s);
		UseFont(systemFont, 12);
		Centered(CONCAT('–', s, ':00'), 52, kClockV + 13);
		InvertRect(clock);
	END;

	PROCEDURE Ouch (h, v: INTEGER);
		VAR
			r: Rect;
			i: INTEGER;
	BEGIN
		SetMood(kOuch, 60);
		Play(kSndWrong);
		DrawCost(kMistake);
		SquareRect(h, v, r);
		FOR i := 1 TO 8 DO
			BEGIN
				InvertRect(r);
				Pause(4);
			END;
		DrawSquare(h, v);
		Pause(16);
		DrawClock;
	END;

	FUNCTION StrokeOn (h, v, from, into: INTEGER): BOOLEAN;
		VAR
			did: INTEGER;
	BEGIN
		StrokeOn := TRUE;
		did := Stroke(h, v, from, into);
		IF did = kChanged THEN
			BEGIN
				DrawSquare(h, v);
				TruePixel(h, v);
				CheckLines(h, v);
				CASE into OF
					kFilled:
						Play(kSndFill);
					kCrossed:
						Play(kSndCross);
					OTHERWISE
						Play(kSndErase);
				END;
				IF Solved THEN
					StrokeOn := FALSE;
			END
		ELSE IF did = kWrong THEN
			BEGIN
				StrokeOn := FALSE;
				Ouch(h, v);
			END;
	END;

	PROCEDURE AfterStroke;
	BEGIN
		IF Solved THEN
			Finish
		ELSE IF NOT gBoard.free & (gBoard.seconds = 0) THEN
			TimeUp;
	END;

	PROCEDURE DragStroke (h, v: INTEGER);
		VAR
			from, into, toH, toV, i, steps, atH, atV: INTEGER;
			going: BOOLEAN;
			p: Point;
	BEGIN
		from := gBoard.square[v, h];
		into := StrokeFor(h, v, gShownTool);
		PointAt(h, v);
		going := StrokeOn(h, v, from, into);
		WHILE going & StillDown DO
			BEGIN
				SoundIdle;
				RunClock;
				IF (gNumber = 0) | NOT gBoard.touched THEN		{ ran out of time in the middle of a drag }
					EXIT(DragStroke);
				GetMouse(p);
				IF SquareAt(p, toH, toV) THEN
					IF (toH <> h) | (toV <> v) THEN
						BEGIN
							{ mouse skips squares if you go fast, so fill in the ones between }
							steps := ABS(toH - h);
							IF ABS(toV - v) > steps THEN
								steps := ABS(toV - v);
							i := 1;
							WHILE going & (i <= steps) DO
								BEGIN
									atH := h + (toH - h) * i DIV steps;
									atV := v + (toV - v) * i DIV steps;
									going := StrokeOn(atH, atV, from, into);
									i := i + 1;
								END;
							h := toH;
							v := toV;
							IF going THEN
								PointAt(h, v);
						END;
			END;
		AfterStroke;
		WHILE StillDown DO
			SoundIdle;
	END;

	FUNCTION StrokeKeyDown: BOOLEAN;
		VAR
			keys: KeyMap;
	BEGIN
		GetKeys(keys);
		StrokeKeyDown := keys[49] | keys[36] | keys[76] | keys[52];		{ space, return, enter, PowerBook enter }
	END;

	PROCEDURE KeyStroke;
	BEGIN
		gKeyStroke := StrokeOn(gOverH, gOverV, gKeyFrom, gKeyInto);
		AfterStroke;
	END;

	PROCEDURE TakeKeys;
	BEGIN
		GetMouse(gKeyPoint);
		ObscureCursor;
		IF gOverH < 0 THEN
			PointAt(0, 0);
		gKeys := TRUE;
		DrawSquare(gOverH, gOverV);
	END;

	PROCEDURE MoveRing (dh, dv: INTEGER);
		VAR
			h, v, wasH, wasV: INTEGER;
	BEGIN
		IF NOT gKeys THEN
			TakeKeys
		ELSE
			BEGIN
				wasH := gOverH;
				wasV := gOverV;
				h := wasH + dh;
				v := wasV + dv;
				IF (h >= 0) & (h < gBoard.wide) & (v >= 0) & (v < gBoard.tall) THEN
					BEGIN
						PointAt(h, v);
						DrawSquare(wasH, wasV);
						DrawSquare(h, v);
						gKeyStroke := gKeyStroke & StrokeKeyDown;
						IF gKeyStroke THEN
							KeyStroke;
					END;
			END;
	END;

	PROCEDURE BoardKey (VAR e: EventRecord);
		VAR
			h, v: INTEGER;
	BEGIN
		CASE BAND(e.message, charCodeMask) OF
			28:
				MoveRing(-1, 0);
			29:
				MoveRing(1, 0);
			30:
				MoveRing(0, -1);
			31:
				MoveRing(0, 1);
			OTHERWISE
				;
		END;
		CASE BAND(BSR(e.message, 8), 255) OF		{ key codes, because option messes up the chars }
			36, 49, 52, 76:
				IF e.what = keyDown THEN
					BEGIN
						IF NOT gKeys THEN
							TakeKeys;
						gShownTool := gTool;
						IF BAND(e.modifiers, optionKey + shiftKey) <> 0 THEN
							gShownTool := kPencil + kCrosser - gTool;
						h := gOverH;
						v := gOverV;
						gKeyFrom := gBoard.square[v, h];
						gKeyInto := StrokeFor(h, v, gShownTool);
						KeyStroke;
					END;
			48:
				IF e.what = keyDown THEN
					BEGIN
						gTool := kPencil + kCrosser - gTool;
						gShownTool := gTool;
						DrawTools;
					END;
			OTHERWISE
				;
		END;
	END;

	PROCEDURE PressTool (p: Point);
		VAR
			r, both: Rect;
			tool, was: INTEGER;
	BEGIN
		ToolRect(kPencil, r);
		ToolRect(kCrosser, both);
		UnionRect(r, both, both);
		IF PtInRect(p, both) THEN
			REPEAT
				GetMouse(p);
				was := gTool;
				FOR tool := kPencil TO kCrosser DO
					BEGIN
						ToolRect(tool, r);
						IF PtInRect(p, r) THEN
							gTool := tool;
					END;
				IF (gTool <> was) | (gShownTool <> gTool) THEN
					BEGIN
						gShownTool := gTool;
						DrawTools;
					END;
			UNTIL NOT StillDown;
	END;

	PROCEDURE TakeHint;
		VAR
			column: BOOLEAN;
			cost, line, i, h, v: INTEGER;
	BEGIN
		EndKeys;
		cost := HintCost;
		IF cost > 0 THEN
			BEGIN
				InitCursor;
				i := NoteAlert(kExtraHintAlert, @AlertIdle);
				RedrawBoard;
				StartSeconds;
				IF i <> 1 THEN
					EXIT(TakeHint);
			END;
		GiveHint(column, line);
		DrawIn(gBoardWindow);
		Play(kSndChosen);
		IF cost > 0 THEN
			DrawCost(cost);
		IF column THEN
			PointAt(line, -1)
		ELSE
			PointAt(-1, line);
		h := line;
		v := line;
		FOR i := 0 TO kMost DO
			BEGIN
				IF column THEN
					v := i
				ELSE
					h := i;
				IF (h < gBoard.wide) & (v < gBoard.tall) THEN
					BEGIN
						DrawSquare(h, v);
						TruePixel(h, v);
						CheckLines(h, v);
						Pause(2);
					END;
			END;
		Pause(30);
		DrawClock;
		StartSeconds;
		IF Solved THEN
			Finish;
	END;

	PROCEDURE PressBoard (p: Point; modifiers: INTEGER);
		VAR
			c: ControlHandle;
			h, v: INTEGER;
	BEGIN
		DrawIn(gBoardWindow);
		IF PressNote(gBoardWindow, p) THEN
			StartSeconds
		ELSE IF gState = kFinished THEN
			ClosePuzzle
		ELSE IF FindControl(p, gBoardWindow, c) <> 0 THEN
			BEGIN
				IF TrackControl(c, p, NIL) <> 0 THEN
					TakeHint;
			END
		ELSE IF SquareAt(p, h, v) THEN
			BEGIN
				gShownTool := gTool;
				EndKeys;
				IF BAND(modifiers, optionKey + shiftKey) <> 0 THEN
					gShownTool := kPencil + kCrosser - gTool;
				DragStroke(h, v);
			END
		ELSE
			PressTool(p);
	END;

	PROCEDURE SetTrial (on: BOOLEAN);
	BEGIN
		gPrefs^.trial := on;
		NameWindow;
	END;

	PROCEDURE DoButton (i: INTEGER);
		VAR
			hit, n: INTEGER;
	BEGIN
		CASE i OF
			1, 2:
				BEGIN
					SetTrial(i = 2);
					ShowFolder(gPrefs^.folder);
				END;
			3:
				BEGIN
					n := gPrefs^.keptNumber;
					IF n > 0 THEN
						BEGIN
							SetTrial(gPrefs^.kept.free);
							gPrefs^.chosen[(n - 1) DIV kEach + 1] := (n - 1) MOD kEach + 1;
							ShowFolder((n - 1) DIV kEach + 1);
							OpenPuzzle;
						END;
				END;
			4:
				hit := Alert(kHowAlert, @AlertIdle);
		END;
	END;

	PROCEDURE PressFolder (p: Point);
		VAR
			c: ControlHandle;
			i: INTEGER;
			r: Rect;
			was, now: BOOLEAN;
	BEGIN
		DrawIn(gFolderWindow);
		IF PressNote(gFolderWindow, p) THEN
			EXIT(PressFolder);
		IF gTitle THEN
			BEGIN
				IF FindControl(p, gFolderWindow, c) <> 0 THEN
					IF TrackControl(c, p, NIL) <> 0 THEN
						FOR i := 1 TO 4 DO
							IF c = gButtons[i] THEN
								BEGIN
									DoButton(i);
									EXIT(PressFolder);
								END;
			END
		ELSE
			BEGIN
				FOR i := 1 TO kCreditsTab DO
					BEGIN
						TabRect(i, r);
						IF PtInRect(p, r) & (i <> OpenTab) THEN
							BEGIN
								ShowFolder(i);
								EXIT(PressFolder);
							END;
					END;
				i := 0;
				IF NOT gCredits THEN
					i := SlotAt(p);
				IF i > 0 THEN
					BEGIN
						Choose(i);
						SlotRect(i, r);
						was := FALSE;
						REPEAT
							now := PtInRect(p, r);
							IF now <> was THEN
								DrawSlot(i, now);
							was := now;
							GetMouse(p);
						UNTIL NOT StillDown;
						IF was THEN
							BEGIN
								DrawSlot(i, FALSE);
								OpenPuzzle;
							END;
					END;
			END;
	END;

	PROCEDURE Allow (m: MenuHandle; item: INTEGER; on: BOOLEAN);
	BEGIN
		IF on THEN
			EnableItem(m, item)
		ELSE
			DisableItem(m, item);
	END;

	FUNCTION CanCopy (VAR p: PuzzleRec): BOOLEAN;
		VAR
			n: INTEGER;
			name: Str255;
	BEGIN
		CanCopy := FALSE;
		n := 0;
		IF (FrontWindow = gFolderWindow) & NOT gTitle & NOT gCredits THEN
			n := gFrom + gPrefs^.chosen[gPrefs^.folder]
		ELSE IF (FrontWindow = gBoardWindow) & (gState = kFinished) THEN
			n := gNumber;
		IF n > 0 THEN
			IF gPrefs^.score[n].times > 0 THEN
				CanCopy := PuzzleHere(n, p, name);
	END;

	PROCEDURE FixMenus;
		VAR
			m: MenuHandle;
			front: WindowPtr;
			ours: BOOLEAN;
			p: PuzzleRec;
			i: INTEGER;
	BEGIN
		front := FrontWindow;
		ours := (front = gFolderWindow) | (front = gBoardWindow);
		m := GetMHandle(mFile);
		Allow(m, iOpen, (front = gFolderWindow) & NOT gTitle & NOT gCredits);
		Allow(m, iClose, front <> NIL);
		m := GetMHandle(mEdit);
		Allow(m, 1, NOT ours);
		Allow(m, 3, NOT ours);
		Allow(m, iCopy, NOT ours | CanCopy(p));
		Allow(m, 5, NOT ours);
		Allow(m, 6, NOT ours);
		m := GetMHandle(mPuzzle);
		Allow(m, iStartOver, (front = gBoardWindow) & (gState = kPlaying) & gBoard.touched);
		Allow(m, iTrial, gNumber = 0);
		CheckItem(m, iTrial, gPrefs^.trial);
		CheckItem(m, iSound, gSoundOn);
		CheckItem(m, iMusic, gMusicOn);
		FOR i := 1 TO kFolders DO
			BEGIN
				Allow(m, iFolders + i, gNumber = 0);
				CheckItem(m, iFolders + i, NOT gTitle & (OpenTab = i));
			END;
		Allow(m, iReset, gNumber = 0);
	END;

	PROCEDURE CopyArt;
		VAR
			p: PuzzleRec;
			h: PicHandle;
			r: Rect;
			err: LONGINT;
	BEGIN
		IF CanCopy(p) THEN
			BEGIN
				SetPort(gFolderWindow);
				SetRect(r, 0, 0, 32, 32);
				ClipRect(gFolderWindow^.portRect);
				h := OpenPicture(r);
				DrawBits32(p.art, r, srcCopy);
				ClosePicture;
				err := ZeroScrap;
				HLock(Handle(h));
				err := PutScrap(GetHandleSize(Handle(h)), 'PICT', Ptr(h^));
				KillPicture(h);
			END;
	END;

	PROCEDURE CloseFront;
		VAR
			w: WindowPtr;
	BEGIN
		w := FrontWindow;
		IF w = gBoardWindow THEN
			gStayed := NOT PutAway
		ELSE IF w = gFolderWindow THEN
			BEGIN
				IF gTitle THEN
					gDone := TRUE
				ELSE
					ShowFolder(0);
			END
		ELSE IF w <> NIL THEN
			IF WindowPeek(w)^.windowKind < 0 THEN
				CloseDeskAcc(WindowPeek(w)^.windowKind);
	END;

	PROCEDURE ResetProgress;
		VAR
			i: INTEGER;
	BEGIN
		InitCursor;
		IF CautionAlert(kResetAlert, @AlertIdle) = 1 THEN
			BEGIN
				FOR i := 1 TO kPuzzles DO
					gPrefs^.score[i].times := 0;
				FOR i := 1 TO kFolders DO
					gPrefs^.chosen[i] := 1;
				gPrefs^.keptNumber := 0;
				SavePrefs;
				IF gTitle THEN
					ShowFolder(0)
				ELSE
					ShowFolder(1);
			END;
	END;

	PROCEDURE DoMenu (choice: LONGINT);
		VAR
			menu, item, hit: INTEGER;
			name: Str255;
			old: GrafPtr;
	BEGIN
		menu := HiWrd(choice);
		item := LoWrd(choice);
		CASE menu OF
			{ Steve wants a "Register..." item in here. ask him again after xmas }
			mApple:
				IF item = iAbout THEN
					hit := Alert(kAboutAlert, @AlertIdle)
				ELSE IF item = iHow THEN
					hit := Alert(kHowAlert, @AlertIdle)
				ELSE
					BEGIN
						GetPort(old);
						GetItem(GetMHandle(mApple), item, name);
						hit := OpenDeskAcc(name);
						SetPort(old);
					END;
			mFile:
				CASE item OF
					iOpen:
						OpenPuzzle;
					iClose:
						CloseFront;
					iQuit:
						gDone := PutAway;
				END;
			mEdit:
				IF NOT SystemEdit(item - 1) THEN
					IF item = iCopy THEN
						CopyArt;
			mPuzzle:
				CASE item OF
					iStartOver:
						IF CautionAlert(kStartOverAlert, @AlertIdle) = 1 THEN
							StartOver;
					iTrial:
						SetTrial(NOT gPrefs^.trial);
					iSound:
						BEGIN
							gSoundOn := NOT gSoundOn;
							IF NOT gSoundOn THEN
								Hush;
						END;
					iMusic:
						SetMusic(NOT gMusicOn);
					iReset:
						ResetProgress;
					OTHERWISE
						IF (item > iFolders) & (item <= iFolders + kFolders) THEN
							ShowFolder(item - iFolders);
				END;
			OTHERWISE
				;
		END;
		HiliteMenu(0);
		StartSeconds;
	END;

	PROCEDURE FlashOpen;
		VAR
			t: LONGINT;
	BEGIN
		HiliteControl(gButtons[1], inButton);
		Delay(8, t);
		HiliteControl(gButtons[1], 0);
	END;

	PROCEDURE DoKey (VAR e: EventRecord);
		VAR
			c: CHAR;
			i: INTEGER;
	BEGIN
		c := CHR(BAND(e.message, charCodeMask));
		IF FrontWindow = gBoardWindow THEN
			BEGIN
				DrawIn(gBoardWindow);
				IF gState = kPlaying THEN
					BoardKey(e)
				ELSE IF e.what = keyDown THEN
					ClosePuzzle;
			END
		ELSE IF (FrontWindow = gFolderWindow) & gTitle THEN
			BEGIN
				IF (ORD(c) = 3) | (ORD(c) = 13) THEN
					BEGIN
						FlashOpen;
						DoButton(1);
					END;
			END
		ELSE IF (FrontWindow = gFolderWindow) & NOT gCredits THEN
			BEGIN
				i := gPrefs^.chosen[gPrefs^.folder];
				CASE ORD(c) OF
					3, 13:
						OpenPuzzle;
					28:
						Choose(i - 1);
					29:
						Choose(i + 1);
					30:
						Choose(i - kAcross);
					31:
						Choose(i + kAcross);
					OTHERWISE
						;
				END;
			END;
	END;

	PROCEDURE DoMouse (VAR e: EventRecord);
		VAR
			w: WindowPtr;
			r: Rect;
	BEGIN
		CASE FindWindow(e.where, w) OF
			inMenuBar:
				BEGIN
					InitCursor;
					FixMenus;
					DoMenu(MenuSelect(e.where));
				END;
			inSysWindow:
				SystemClick(e, w);
			inDrag:
				BEGIN
					r := screenBits.bounds;
					InsetRect(r, 4, 4);
					DragWindow(w, e.where, r);
					StartSeconds;
				END;
			inGoAway:
				IF TrackGoAway(w, e.where) THEN
					CloseFront;
			inContent:
				IF w <> FrontWindow THEN
					SelectWindow(w)
				ELSE
					BEGIN
						SetPort(w);
						GlobalToLocal(e.where);
						IF w = gBoardWindow THEN
							PressBoard(e.where, e.modifiers)
						ELSE IF w = gFolderWindow THEN
							PressFolder(e.where);
					END;
			OTHERWISE
				;
		END;
	END;

	PROCEDURE DoActivate (w: WindowPtr);
	BEGIN
		IF w = gFolderWindow THEN
			BEGIN
				DrawIn(w);
				IF gTitle THEN
					RingButton(gButtons[1], w);
			END;
		StartSeconds;
	END;

	PROCEDURE DoEvent (VAR e: EventRecord);
		VAR
			w: WindowPtr;
			c: CHAR;
			old: GrafPtr;
	BEGIN
		CASE e.what OF
			mouseDown:
				DoMouse(e);
			keyDown, autoKey:
				BEGIN
					c := CHR(BAND(e.message, charCodeMask));
					IF BAND(e.modifiers, cmdKey) <> 0 THEN
						BEGIN
							IF e.what = keyDown THEN
								BEGIN
									FixMenus;
									DoMenu(MenuKey(c));
								END;
						END
					ELSE
						DoKey(e);
				END;
			updateEvt:
				BEGIN
					w := WindowPtr(e.message);
					GetPort(old);
					BeginUpdate(w);
					DrawIn(w);
					IF w = gFolderWindow THEN
						DrawFolder
					ELSE IF (w = gBoardWindow) & (gNumber > 0) THEN
						DrawBoard;
					EndUpdate(w);
					SetPort(old);
				END;
			activateEvt:
				DoActivate(WindowPtr(e.message));
			app4Evt:
				IF BAND(BROTL(e.message, 8), $FF) = 1 THEN		{ suspend/resume }
					BEGIN
						gAway := NOT ODD(e.message);
						IF gAway THEN
							BEGIN
								SetTune(kNoTune);
								Hush;
							END
						ELSE
							InitCursor;
						StartSeconds;
					END;
			OTHERWISE
				;
		END;
	END;

	PROCEDURE Watch;
		VAR
			p: Point;
			h, v, tool, lookH, lookV: INTEGER;
			keys: KeyMap;
			over: BOOLEAN;
	BEGIN
		DrawIn(gBoardWindow);
		GetMouse(p);
		IF gKeys THEN
			IF (p.h <> gKeyPoint.h) | (p.v <> gKeyPoint.v) THEN
				EndKeys;
		IF gKeys THEN
			BEGIN
				over := TRUE;
				h := gOverH;
				v := gOverV;
			END
		ELSE
			over := SquareAt(p, h, v);
		IF (h <> gOverH) | (v <> gOverV) THEN
			PointAt(h, v);
		GetKeys(keys);
		tool := gTool;
		IF keys[58] | keys[56] THEN		{ option, shift }
			tool := kPencil + kCrosser - gTool;
		IF tool <> gShownTool THEN
			BEGIN
				gShownTool := tool;
				DrawTools;
			END;
		IF NOT over THEN
			SetCursor(arrow)
		ELSE IF gShownTool = kPencil THEN
			SetCursor(gPencil^^)
		ELSE
			SetCursor(gCross^^);
		IF (gMoodEnds > 0) & (TickCount > gMoodEnds) THEN
			SetMood(kCalm, 0);
		IF (gMood = kCalm) & NOT gBoard.free & (gBoard.seconds <= 180) THEN
			SetMood(kWorried, 0);
		lookH := 0;
		lookV := 0;
		IF over THEN
			BEGIN
				lookH := h * 3 DIV gBoard.wide - 1;
				lookV := v * 3 DIV gBoard.tall - 1;
			END;
		IF (gMoodEnds = 0) & ((lookH <> gLookH) | (lookV <> gLookV)) THEN
			BEGIN
				gLookH := lookH;
				gLookV := lookV;
				DrawFace;
			END;
	END;

	PROCEDURE Idle;
		VAR
			p: Point;
			i: INTEGER;
	BEGIN
		IF gAway | ((gNumber > 0) & (gState = kFinished)) THEN
			SetTune(kNoTune)
		ELSE IF gNumber > 0 THEN
			SetTune(kPuzzleTune + (gNumber - 1) DIV (3 * kEach))
		ELSE IF gTitle | gCredits THEN
			SetTune(kTitleTune)
		ELSE
			SetTune(kFolderTune);
		gHurry := (gNumber > 0) & NOT gBoard.free & (gBoard.seconds <= 300);
		SoundIdle;
		IF NOT gAway & (gNumber > 0) & (FrontWindow = gBoardWindow) THEN
			CASE gState OF
				kPlaying:
					BEGIN
						Watch;
						RunClock;
						IF gNumber > 0 THEN
							FixHint;
					END;
				OTHERWISE
					SetCursor(arrow);
			END
		ELSE IF NOT gAway THEN
			BEGIN
				SetCursor(arrow);
				IF gTitle & (FrontWindow = gFolderWindow) THEN
					BEGIN
						DrawIn(gFolderWindow);
						GetMouse(p);
						LookAt(p);
					END
				ELSE IF (FrontWindow = gFolderWindow) & NOT gCredits THEN
					BEGIN
						SetPort(gFolderWindow);
						GetMouse(p);
						{ only if the mouse moved, otherwise it fights with the arrow keys }
						IF (p.h <> gLast.h) | (p.v <> gLast.v) THEN
							BEGIN
								gLast := p;
								i := SlotAt(p);
								IF i > 0 THEN
									Choose(i);
							END;
					END;
			END;
	END;

	PROCEDURE StartPrefs;
		VAR
			i: INTEGER;
	BEGIN
		gPrefs := PrefsPtr(NewPtrClear(SIZEOF(Prefs)));
		IF gPrefs = NIL THEN
			BEGIN
				i := StopAlert(kFatalAlert, @AlertIdle);
				ExitToShell;
			END;
		IF NOT ReadPrefs(Ptr(gPrefs), SIZEOF(Prefs)) | (gPrefs^.version <> kPrefsVersion) THEN
			BEGIN
				DisposPtr(Ptr(gPrefs));
				gPrefs := PrefsPtr(NewPtrClear(SIZEOF(Prefs)));
				gPrefs^.version := kPrefsVersion;
				gPrefs^.sound := TRUE;
				gPrefs^.music := TRUE;
				gPrefs^.folder := 1;
				FOR i := 1 TO kFolders DO
					gPrefs^.chosen[i] := 1;
			END;
		gSoundOn := gPrefs^.sound;
		gMusicOn := gPrefs^.music;
	END;

	PROCEDURE SizeBoard;

		FUNCTION Between (n, least, most: INTEGER): INTEGER;
		BEGIN
			IF n > most THEN
				n := most;
			IF n < least THEN
				n := least;
			Between := n;
		END;

	BEGIN
		gBoardWide := Between(screenBits.bounds.right - 24, kWide, kMostWide);
		gBoardTall := Between(screenBits.bounds.bottom - 46, kTall, kMostTall);
	END;

	FUNCTION MakeWindow (title: Str255; wide, tall: INTEGER): WindowPtr;
		VAR
			r: Rect;
			screen: Rect;
	BEGIN
		screen := screenBits.bounds;
		SetRect(r, 0, 0, wide, tall);
		OffsetRect(r, (screen.right - wide) DIV 2, 41 + (screen.bottom - 41 - tall) DIV 3);
		IF r.bottom > screen.bottom - 3 THEN
			OffsetRect(r, 0, screen.bottom - 3 - r.bottom);
		IF gHasColorQD THEN
			MakeWindow := NewCWindow(NIL, r, title, FALSE, noGrowDocProc, WindowPtr(-1), TRUE, 0)
		ELSE
			MakeWindow := NewWindow(NIL, r, title, FALSE, noGrowDocProc, WindowPtr(-1), TRUE, 0);
	END;

	PROCEDURE StartUp;
		VAR
			i: INTEGER;
			s: Str255;
			r: Rect;
	BEGIN
		InitGraf(@thePort);
		InitFonts;
		FlushEvents(everyEvent, 0);
		InitWindows;
		InitMenus;
		TEInit;
		InitDialogs(NIL);
		InitCursor;
		InitGear;
		SetMenuBar(GetNewMBar(128));
		AddResMenu(GetMHandle(mApple), 'DRVR');
		DrawMenuBar;
		gPencil := GetCursor(128);
		gCross := GetCursor(129);
		gNote := GetCursor(130);
		FOR i := 1 TO 2 DO
			BEGIN
				gDigits[i] := GetResource('DIGT', 127 + i);
				MoveHHi(gDigits[i]);
				HLock(gDigits[i]);
			END;
		FOR i := kCalm TO kDead DO
			BEGIN
				gFaces[i] := GetResource('FACE', 128 + i);
				MoveHHi(gFaces[i]);
				HLock(gFaces[i]);
			END;
		StartPrefs;
		MakeLogo;
		SetFolder(gPrefs^.folder);
		gNumber := 0;
		gEyeH := 0;
		gEyeV := 0;
		gTool := kPencil;
		SizeBoard;
		gBoardWindow := MakeWindow('', gBoardWide, gBoardTall);
		gFolderWindow := MakeWindow('Iconogram', kWide, kTall);
		FOR i := 1 TO 4 DO
			BEGIN
				SetRect(r, 259, 124 + (i - 1) * 38, 389, 146 + (i - 1) * 38);
				CASE i OF
					1:
						s := 'Play';
					2:
						s := 'Time Trial';
					3:
						s := 'Continue';
					4:
						s := 'How to Play';
				END;
				gButtons[i] := NewControl(gFolderWindow, r, s, TRUE, 0, 0, 1, pushButProc, 0);
			END;
		HiliteControl(gButtons[3], 255 * ORD(gPrefs^.keptNumber = 0));
		SetRect(r, 8, 232, 96, 252);
		gHint := NewControl(gBoardWindow, r, 'Free Hint', TRUE, 0, 0, 1, pushButProc, 0);
		gTitle := TRUE;
		gCredits := FALSE;
		SelectWindow(gFolderWindow);
		ShowWindow(gFolderWindow);
	END;

	PROCEDURE MainLoop;
		VAR
			e: EventRecord;
			got: BOOLEAN;
	BEGIN
		REPEAT
			IF gHasWNE THEN
				got := WaitNextEvent(everyEvent, e, 2, NIL)
			ELSE
				BEGIN
					SystemTask;
					got := GetNextEvent(everyEvent, e);
				END;
			IF got THEN
				DoEvent(e);
			Idle;
		UNTIL gDone;
	END;

BEGIN
	MaxApplZone;
	MoreMasters;
	MoreMasters;
	StartUp;
	MainLoop;
	SavePrefs;
	StopMusic;
	Hush;
END.
