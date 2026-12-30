#include "Types.r"
#include "SysTypes.r"

include "Iconogram.rsrc";

resource 'MBAR' (128) { { 128, 129, 130, 131 } };
resource 'MENU' (128) { 128, textMenuProc, 0x7FFFFFFB, enabled, apple, {
	"About Iconogram\0xC9", noIcon, noKey, noMark, plain;
	"How to Play\0xC9", noIcon, noKey, noMark, plain;
	"-", noIcon, noKey, noMark, plain } };
resource 'MENU' (129) { 129, textMenuProc, 0x7FFFFFFB, enabled, "File", {
	"Open", noIcon, "O", noMark, plain;
	"Close", noIcon, "W", noMark, plain;
	"-", noIcon, noKey, noMark, plain;
	"Quit", noIcon, "Q", noMark, plain } };
resource 'MENU' (130) { 130, textMenuProc, 0x7FFFFFFD, enabled, "Edit", {
	"Undo", noIcon, "Z", noMark, plain;
	"-", noIcon, noKey, noMark, plain;
	"Cut", noIcon, "X", noMark, plain;
	"Copy", noIcon, "C", noMark, plain;
	"Paste", noIcon, "V", noMark, plain;
	"Clear", noIcon, noKey, noMark, plain } };
resource 'MENU' (131) { 131, textMenuProc, 0x7FFF7FDD, enabled, "Puzzle", {
	"Start Over\0xC9", noIcon, noKey, noMark, plain;
	"-", noIcon, noKey, noMark, plain;
	"Time Trial", noIcon, "T", noMark, plain;
	"Sound", noIcon, noKey, noMark, plain;
	"Music", noIcon, "M", noMark, plain;
	"-", noIcon, noKey, noMark, plain;
	"Level 1", noIcon, "1", noMark, plain;
	"Level 2", noIcon, "2", noMark, plain;
	"Level 3", noIcon, "3", noMark, plain;
	"Level 4", noIcon, "4", noMark, plain;
	"Level 5", noIcon, "5", noMark, plain;
	"Level 6", noIcon, "6", noMark, plain;
	"Level 7", noIcon, "7", noMark, plain;
	"Level 8", noIcon, "8", noMark, plain;
	"Level 9", noIcon, "9", noMark, plain;
	"-", noIcon, noKey, noMark, plain;
	"Reset Progress\0xC9", noIcon, noKey, noMark, plain } };

/* 13 pixels between buttons, 23 next to the icon. (per IM VI 2-28) */
#define Quietly { OK, visible, silent; OK, visible, silent; OK, visible, silent; OK, visible, silent }
#define Beep1 { OK, visible, sound1; OK, visible, sound1; OK, visible, sound1; OK, visible, sound1 }
#define SafeFirst { Cancel, visible, sound1; Cancel, visible, sound1; Cancel, visible, sound1; Cancel, visible, sound1 }
resource 'ALRT' (128, purgeable) { {36, 11, 318, 501}, 128, Quietly };
resource 'DITL' (128, purgeable) { {
	{249, 407, 269, 477}, Button { enabled, "OK" };
	{13, 78, 45, 477}, StaticText { disabled, "Iconogram 1.0\n\0xA9 1996 Pushpin Software. All rights reserved." };
	{55, 78, 103, 477}, StaticText { disabled, "Terry, technical\nGordon, visuals\nSteve (not that Steve), direction" };
	{113, 78, 145, 477}, StaticText { disabled, "Pictures from the icons and fonts of the Macintosh. Cairo and Macintosh icons by Susan Kare" };
	{155, 78, 235, 477}, StaticText { disabled, "Shareware\nIf you like Iconogram, send $10 to:\nPushpin Software, 1810 W Detroit, Broken Arrow, OK 74012\nInclude a return address if you'd like news about future software" };
	{13, 23, 45, 55}, Icon { disabled, 128 } } };
/* if you change the words, make sure they still fit in the box! */
resource 'ALRT' (129, purgeable) { {29, 21, 333, 491}, 129, Quietly };
resource 'DITL' (129, purgeable) { {
	{279, 387, 299, 457}, Button { enabled, "OK" };
	{24, 23, 151, 150}, Picture { disabled, 128 };
	{16, 173, 48, 457}, StaticText { disabled, "Each number tells you how many black squares sit together in that line." };
	{58, 173, 90, 457}, StaticText { disabled, "So 1 1 means one black square, a gap, and then one more." };
	{100, 173, 132, 457}, StaticText { disabled, "Use the mouse, or move with the arrow keys and press Space to mark a square." };
	{142, 173, 190, 457}, StaticText { disabled, "Press Tab to switch the pen and the cross, or hold down Option to switch temporarily." };
	{200, 23, 232, 457}, StaticText { disabled, "Each mistake costs one minute. The first hint in a puzzle is free, and extra hints cost five minutes each." };
	{242, 23, 274, 457}, StaticText { disabled, "Time Trial has no limit. There are no hints, and it won\0xD5t tell you about your mistakes." } } };
resource 'ALRT' (130, purgeable) { {180, 146, 294, 486}, 130, Quietly };
resource 'DITL' (130, purgeable) { {
	{81, 237, 101, 327}, Button { enabled, "Try Again" };
	{81, 134, 101, 224}, Button { enabled, "Give Up" };
	{13, 78, 68, 327}, StaticText { disabled, "Time is up. Do you want to try this puzzle again from the start?" } ;
	{13, 23, 45, 55}, Icon { disabled, 129 } } };
resource 'ALRT' (131, purgeable) { {70, 86, 184, 426}, 131, Beep1 };
resource 'DITL' (131, purgeable) { {
	{81, 257, 101, 327}, Button { enabled, "OK" };
	{13, 78, 68, 327}, StaticText { disabled, "Your puzzles and times can\0xD5t be saved on this disk. You can keep playing." } } };
resource 'ALRT' (132, purgeable) { {70, 86, 184, 426}, 132, SafeFirst };
resource 'DITL' (132, purgeable) { {
	{81, 237, 101, 327}, Button { enabled, "Start Over" };
	{81, 154, 101, 224}, Button { enabled, "Cancel" };
	{13, 78, 68, 327}, StaticText { disabled, "Start this puzzle over? You will lose what you have filled in, and the clock will be set back." } } };
resource 'ALRT' (133, purgeable) { {70, 86, 184, 426}, 133, Beep1 };
resource 'DITL' (133, purgeable) { {
	{81, 257, 101, 327}, Button { enabled, "OK" };
	{13, 78, 68, 327}, StaticText { disabled, "There isn\0xD5t enough memory for Iconogram, or part of it is missing." } } };

resource 'ALRT' (134, purgeable) { {180, 146, 270, 476}, 134, Quietly };
resource 'DITL' (134, purgeable) { {
	{57, 227, 77, 317}, Button { enabled, "Extra Hint" };
	{57, 144, 77, 214}, Button { enabled, "Cancel" };
	{13, 78, 45, 317}, StaticText { disabled, "Do you want an extra hint? It costs five minutes." } } };
resource 'ALRT' (135, purgeable) { {70, 76, 200, 436}, 135, Quietly };
resource 'DITL' (135, purgeable) { {
	{97, 277, 117, 347}, Button { enabled, "Save" };
	{97, 194, 117, 264}, Button { enabled, "Cancel" };
	{97, 78, 117, 158}, Button { enabled, "Give Up" };
	{13, 78, 77, 347}, StaticText { disabled, "Save \0xD2^0\0xD3 so that you can finish it later?^1" } } };
resource 'ALRT' (136, purgeable) { {70, 76, 200, 436}, 136, SafeFirst };
resource 'DITL' (136, purgeable) { {
	{97, 277, 117, 347}, Button { enabled, "Reset" };
	{97, 194, 117, 264}, Button { enabled, "Cancel" };
	{13, 78, 77, 347}, StaticText { disabled, "Reset your progress? Every puzzle will be unsolved again, and all your times will be lost. You can\0xD5t undo this." } } };

type 'IcGm' as 'STR ';
resource 'IcGm' (0, purgeable) { "Iconogram 1.0" };
resource 'FREF' (128, purgeable) { 'APPL', 0, "" };
resource 'BNDL' (128, purgeable) { 'IcGm', 0, { 'ICN#', { 0, 128 }, 'FREF', { 0, 128 } } };
data 'SIZE' (-1) { $"5880 0006 0000 0004 0000" };	/* 384K, 256K min */
resource 'vers' (1) { 0x01, 0x00, release, 0x00, verUS, "1.0", "1.0, \0xA9 1996 Pushpin Software" };
