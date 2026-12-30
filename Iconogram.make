#	Iconogram.make - builds Iconogram with MPW 3.2 or later.
#	Set the directory to the folder with this file in it, and then:  BuildProgram Iconogram

Objects = Rules.p.o Gear.p.o Iconogram.p.o

Resources = App.r Iconogram.rsrc

Iconogram ƒƒ Iconogram.make {Resources} {Objects}
	Rez App.r -o Iconogram
	Link -t APPL -c IcGm -o Iconogram ∂
		{Objects} ∂
		"{Libraries}Runtime.o" ∂
		"{Libraries}Interface.o" ∂
		"{PLibraries}PasLib.o"
	SetFile -a B Iconogram

Rules.p.o ƒ Rules.p
	Pascal Rules.p

Gear.p.o ƒ Gear.p
	Pascal Gear.p

Iconogram.p.o ƒ Iconogram.p Rules.p Gear.p
	Pascal Iconogram.p
