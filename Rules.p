{ Rules.p - just the puzzle logic. no Toolbox calls in here so i can test it by itself }

UNIT Rules;

INTERFACE

	USES
		Types;

	CONST
		kMost = 31;
		kMostRuns = 16;

		kEmpty = 0;
		kFilled = 1;
		kCrossed = 2;

		kPencil = 1;
		kCrosser = 2;

		kNothing = 0;
		kChanged = 1;
		kWrong = 2;

		kQuiet = 0;
		kWarn = 1;
		kTimeUp = 2;

		kMistake = 1;		{ minutes }
		kExtraHint = 5;

	TYPE
		Bits32 = ARRAY [0..kMost] OF LONGINT;
		PuzzleRec = RECORD
				wide, tall: INTEGER;
				artH, artV: INTEGER;
				solution: Bits32;
				art: Bits32;
			END;
		PuzzlePtr = ^PuzzleRec;
		PuzzleHandle = ^PuzzlePtr;

		OneLine = ARRAY [0..kMost] OF INTEGER;
		Runs = RECORD
				count: INTEGER;
				run: ARRAY [1..kMostRuns] OF INTEGER;
			END;

		Board = RECORD
				wide, tall: INTEGER;
				free: BOOLEAN;		{ time trial }
				hinted: BOOLEAN;
				touched: BOOLEAN;
				seconds: INTEGER;
				missing, extra: INTEGER;
				square: ARRAY [0..kMost, 0..kMost] OF INTEGER;
			END;

		KeptBoard = RECORD
				begun, free, hinted: BOOLEAN;
				seconds: INTEGER;
				spare: INTEGER;		{ not used now, but taking it out wipes everybodys times }
				filled, crossed: Bits32;
			END;

	VAR
		gBoard: Board;
		gSolution: Bits32;
		gRowRuns, gColRuns: ARRAY [0..kMost] OF Runs;

	FUNCTION InPicture (VAR p: Bits32; h, v: INTEGER): BOOLEAN;
	PROCEDURE NewBoard (VAR p: PuzzleRec; free: BOOLEAN; minutes: INTEGER);
	FUNCTION StrokeFor (h, v, tool: INTEGER): INTEGER;
	FUNCTION Stroke (h, v, from, into: INTEGER): INTEGER;
	FUNCTION HintCost: INTEGER;
	FUNCTION CanHint: BOOLEAN;
	PROCEDURE GiveHint (VAR column: BOOLEAN; VAR line: INTEGER);
	FUNCTION RowDone (v: INTEGER): BOOLEAN;
	FUNCTION ColDone (h: INTEGER): BOOLEAN;
	FUNCTION Solved: BOOLEAN;
	FUNCTION PassSecond: INTEGER;
	PROCEDURE KeepBoard (VAR k: KeptBoard);
	PROCEDURE ResumeBoard (VAR p: PuzzleRec; VAR k: KeptBoard);

IMPLEMENTATION

	FUNCTION InPicture (VAR p: Bits32; h, v: INTEGER): BOOLEAN;
	BEGIN
		InPicture := BTST(p[v], 31 - h);
	END;

	PROCEDURE FindRuns (VAR a: OneLine; count: INTEGER; VAR r: Runs);
		VAR
			i, n: INTEGER;
	BEGIN
		r.count := 0;
		n := 0;
		FOR i := 0 TO count DO
			IF (i < count) & (a[i] = kFilled) THEN
				n := n + 1
			ELSE IF n > 0 THEN
				BEGIN
					r.count := r.count + 1;
					r.run[r.count] := n;
					n := 0;
				END;
	END;

	PROCEDURE CountLeft;
		VAR
			h, v: INTEGER;
	BEGIN
		WITH gBoard DO
			BEGIN
				missing := 0;
				extra := 0;
				FOR v := 0 TO tall - 1 DO
					FOR h := 0 TO wide - 1 DO
						IF InPicture(gSolution, h, v) THEN
							BEGIN
								IF square[v, h] <> kFilled THEN
									missing := missing + 1;
							END
						ELSE IF square[v, h] = kFilled THEN
							extra := extra + 1;
			END;
	END;

	PROCEDURE SetSolution (VAR p: PuzzleRec);
		VAR
			h, v: INTEGER;
			a: OneLine;
	BEGIN
		gSolution := p.solution;
		gBoard.wide := p.wide;
		gBoard.tall := p.tall;
		FOR v := 0 TO p.tall - 1 DO
			BEGIN
				FOR h := 0 TO p.wide - 1 DO
					a[h] := ORD(InPicture(gSolution, h, v));
				FindRuns(a, p.wide, gRowRuns[v]);
			END;
		FOR h := 0 TO p.wide - 1 DO
			BEGIN
				FOR v := 0 TO p.tall - 1 DO
					a[v] := ORD(InPicture(gSolution, h, v));
				FindRuns(a, p.tall, gColRuns[h]);
			END;
		CountLeft;
	END;

	PROCEDURE NewBoard (VAR p: PuzzleRec; free: BOOLEAN; minutes: INTEGER);
		VAR
			h, v: INTEGER;
	BEGIN
		FOR v := 0 TO kMost DO
			FOR h := 0 TO kMost DO
				gBoard.square[v, h] := kEmpty;
		gBoard.free := free;
		gBoard.hinted := FALSE;
		gBoard.touched := FALSE;
		IF free THEN
			gBoard.seconds := 0
		ELSE
			gBoard.seconds := minutes * 60;
		SetSolution(p);
	END;

	{ first square decides for the whole drag, same as FatBits }
	FUNCTION StrokeFor (h, v, tool: INTEGER): INTEGER;
	BEGIN
		StrokeFor := tool;
		IF gBoard.square[v, h] = tool THEN
			StrokeFor := kEmpty;
	END;

	FUNCTION Stroke (h, v, from, into: INTEGER): INTEGER;
		VAR
			right: BOOLEAN;
	BEGIN
		Stroke := kNothing;
		WITH gBoard DO
			IF (square[v, h] = from) & (from <> into) THEN
				BEGIN
					right := InPicture(gSolution, h, v);
					IF NOT free & (from = kFilled) THEN		{ its right, leave it alone }
					ELSE IF NOT free & (into = kFilled) & NOT right THEN
						BEGIN
							touched := TRUE;
							seconds := seconds - kMistake * 60;
							IF seconds < 0 THEN
								seconds := 0;
							Stroke := kWrong;
						END
					ELSE
						BEGIN
							touched := TRUE;
							IF (into = kFilled) & right THEN
								missing := missing - 1
							ELSE IF into = kFilled THEN
								extra := extra + 1
							ELSE IF (from = kFilled) & right THEN
								missing := missing + 1
							ELSE IF from = kFilled THEN
								extra := extra - 1;
							square[v, h] := into;
							Stroke := kChanged;
						END;
				END;
	END;

	PROCEDURE Tell (h, v: INTEGER);
	BEGIN
		IF InPicture(gSolution, h, v) THEN
			gBoard.square[v, h] := kFilled
		ELSE
			gBoard.square[v, h] := kCrossed;
	END;

	{ first one is on the house }
	FUNCTION HintCost: INTEGER;
	BEGIN
		HintCost := 0;
		IF gBoard.hinted THEN
			HintCost := kExtraHint;
	END;

	FUNCTION CanHint: BOOLEAN;
	BEGIN
		CanHint := NOT gBoard.free & (gBoard.missing > 0) & (gBoard.seconds > HintCost * 60);
	END;

	{ picks the row or column with the most left to fill, so never one thats finished }
	PROCEDURE GiveHint (VAR column: BOOLEAN; VAR line: INTEGER);
		VAR
			h, v, i, most: INTEGER;
			inRow, inCol: OneLine;
	BEGIN
		FOR i := 0 TO kMost DO
			BEGIN
				inRow[i] := 0;
				inCol[i] := 0;
			END;
		WITH gBoard DO
			BEGIN
				FOR v := 0 TO tall - 1 DO
					FOR h := 0 TO wide - 1 DO
						IF InPicture(gSolution, h, v) & (square[v, h] <> kFilled) THEN
							BEGIN
								inRow[v] := inRow[v] + 1;
								inCol[h] := inCol[h] + 1;
							END;
				most := 0;
				FOR i := 0 TO kMost DO
					BEGIN
						IF inRow[i] > most THEN
							BEGIN
								most := inRow[i];
								column := FALSE;
								line := i;
							END;
						IF inCol[i] > most THEN
							BEGIN
								most := inCol[i];
								column := TRUE;
								line := i;
							END;
					END;
				IF column THEN
					FOR i := 0 TO tall - 1 DO
						Tell(line, i)
				ELSE
					FOR i := 0 TO wide - 1 DO
						Tell(i, line);
				seconds := seconds - HintCost * 60;
				hinted := TRUE;
				touched := TRUE;
			END;
		CountLeft;
	END;

	{ only looks at the numbers, not the answer, or else dimming them gives it away }
	FUNCTION SameRuns (VAR a: OneLine; count: INTEGER; VAR want: Runs): BOOLEAN;
		VAR
			have: Runs;
			i: INTEGER;
			same: BOOLEAN;
	BEGIN
		FindRuns(a, count, have);
		same := have.count = want.count;
		IF same THEN
			FOR i := 1 TO want.count DO
				IF have.run[i] <> want.run[i] THEN
					same := FALSE;
		SameRuns := same;
	END;

	FUNCTION RowDone (v: INTEGER): BOOLEAN;
		VAR
			a: OneLine;
			h: INTEGER;
	BEGIN
		FOR h := 0 TO gBoard.wide - 1 DO
			a[h] := gBoard.square[v, h];
		RowDone := SameRuns(a, gBoard.wide, gRowRuns[v]);
	END;

	FUNCTION ColDone (h: INTEGER): BOOLEAN;
		VAR
			a: OneLine;
			v: INTEGER;
	BEGIN
		FOR v := 0 TO gBoard.tall - 1 DO
			a[v] := gBoard.square[v, h];
		ColDone := SameRuns(a, gBoard.tall, gColRuns[h]);
	END;

	FUNCTION Solved: BOOLEAN;
	BEGIN
		Solved := (gBoard.missing = 0) & (gBoard.extra = 0);
	END;

	FUNCTION PassSecond: INTEGER;
		VAR
			s: INTEGER;
	BEGIN
		PassSecond := kQuiet;
		IF gBoard.free THEN
			BEGIN
				IF gBoard.seconds < 5999 THEN		{ 99:59 }
					gBoard.seconds := gBoard.seconds + 1;
			END
		ELSE
			BEGIN
				s := gBoard.seconds - 1;
				IF s < 0 THEN
					s := 0;
				gBoard.seconds := s;
				IF s = 0 THEN
					PassSecond := kTimeUp
				ELSE IF (s <= 60) | ((s <= 120) & NOT ODD(s)) | ((s > 120) & (s <= 180) & (s MOD 5 = 0)) THEN
					PassSecond := kWarn;
			END;
	END;

	PROCEDURE KeepBoard (VAR k: KeptBoard);
		VAR
			h, v: INTEGER;
	BEGIN
		k.begun := gBoard.touched;
		k.free := gBoard.free;
		k.hinted := gBoard.hinted;
		k.seconds := gBoard.seconds;
		FOR v := 0 TO kMost DO
			BEGIN
				k.filled[v] := 0;
				k.crossed[v] := 0;
				FOR h := 0 TO kMost DO
					IF gBoard.square[v, h] = kFilled THEN
						BSET(k.filled[v], 31 - h)
					ELSE IF gBoard.square[v, h] = kCrossed THEN
						BSET(k.crossed[v], 31 - h);
			END;
	END;

	PROCEDURE ResumeBoard (VAR p: PuzzleRec; VAR k: KeptBoard);
		VAR
			h, v: INTEGER;
	BEGIN
		NewBoard(p, k.free, 0);
		gBoard.hinted := k.hinted;
		gBoard.touched := TRUE;
		gBoard.seconds := k.seconds;
		FOR v := 0 TO kMost DO
			FOR h := 0 TO kMost DO
				IF InPicture(k.filled, h, v) THEN
					gBoard.square[v, h] := kFilled
				ELSE IF InPicture(k.crossed, h, v) THEN
					gBoard.square[v, h] := kCrossed;
		CountLeft;
	END;

END.
