// Game.as against the game, in the main menu (no hero, no lock scene, no minigame): every read must come back empty and
// none may throw. What it gives inside a minigame (the lock of a chest, the plates, the cursor) cannot be tried here; the
// lock search's choice and its line can, from searches made by hand (LPHTests_GameSearch).

void LPHTests_Game(ULPH_TestRun T)
{
	T.Begin("Game: the main menu");

	// No hero: no lock, and the fallback has no position to search from.
	FName Lock = n"SomeLock";
	T.True(!LPHGame::FindLock(Lock), "FindLock finds no lock in the main menu");
	T.True(Lock.IsNone(), "FindLock leaves the lock empty");

	// No lock scene: nothing visible, nothing settled, nothing highlighted.
	FLPH_Reading Reading = LPHGame::ReadPlates(5);
	T.True(!Reading.bSettled, "ReadPlates(5) is not settled");
	T.EqualInt(Reading.Visible, 0, "ReadPlates(5) sees no plates");
	T.EqualInt(Reading.Holes.Num(), 0, "ReadPlates(5) has no holes");
	T.EqualInt(Reading.Cursor, -1, "ReadPlates(5) has no cursor");
	FLPH_Reading Seven = LPHGame::ReadPlates(7);
	T.True(!Seven.bSettled && Seven.Visible == 0, "ReadPlates(7) is empty too");
	FLPH_Reading Zero = LPHGame::ReadPlates(0);
	T.True(!Zero.bSettled && Zero.Visible == 0, "ReadPlates(0) is empty");
	FLPH_Reading TooMany = LPHGame::ReadPlates(100);
	T.True(!TooMany.bSettled && TooMany.Visible == 0, "ReadPlates(100) is empty");

	T.True(LPHGame::Precision() == 0.0, "Precision is 0 without a hero");

	// The game's own state.
	FString Build = LPHGame::GameBuild();
	T.True(Build.Mid(0, 5) == "Build" && Build.Contains("_CL"), "GameBuild is Build<n>_CL<n>");
	FName Language = LPHGame::DisplayLanguage();
	T.True(!Language.IsNone(), "DisplayLanguage is not None");
	int Graphics = LPHGame::ButtonGraphics();
	T.True(Graphics >= 0 && Graphics <= 4, "ButtonGraphics is 0..4");
	int Input = LPHGame::InputType();
	T.True(Input == 0 || Input == 1, "InputType is 0 or 1");
	FName Gamepad = LPHGame::GamepadName();
	T.True(!Gamepad.IsNone(), "GamepadName is read (the player controller and CommonUI answer in the menu)");

	// The reads above ask the world for actors from global functions: that must find the menu world's actors, or the
	// empty readings above would prove nothing.
	TArray<AActor> Actors;
	GetAllActorsOfClass(AActor::StaticClass(), Actors);
	T.True(Actors.Num() > 0, "GetAllActorsOfClass finds the menu world's actors from a global function");
	TArray<AGothicLockPieceActor> Pieces;
	GetAllActorsOfClass(AGothicLockPieceActor::StaticClass(), Pieces);
	T.EqualInt(Pieces.Num(), 0, "no lock pieces in the main menu");

	if (T.Output != nullptr)
		T.Output.Line(f"game: build {Build}, language {Language}, button graphics {Graphics}, input type {Input}, gamepad {Gamepad}, actors {Actors.Num()}");

	LPHTests_GameSearch(T);
}

FLPH_HeldObject LPHTests_Held(FName Ability, bool bEnded, FName Target, bool bInteractive, FName Lock)
{
	FLPH_HeldObject Held;
	Held.Ability = Ability;
	Held.bEnded = bEnded;
	Held.Target = Target;
	Held.bInteractive = bInteractive;
	Held.Lock = Lock;
	return Held;
}

FLPH_NearLock LPHTests_Near(FName ObjectName, FName Lock, float Distance)
{
	FLPH_NearLock Near;
	Near.ObjectName = ObjectName;
	Near.Lock = Lock;
	Near.Distance = Distance;
	return Near;
}

// PickLock (FindLock's choice) and LockSearchText (the debug line) on what a search could have seen; 2.1.1 made them one
// walk (finding 6 of the review of 2.1.0), and they must choose and write as FindLock and DescribeLockSearch of 2.1.0 did.
void LPHTests_GameSearch(ULPH_TestRun T)
{
	T.Begin("Game: the lock search's choice and its line");
	FName Lock = n"Stale_Lock";
	FLPH_LockSearch NoHero;
	T.True(!LPH::PickLock(NoHero, Lock), "no hero: no lock");
	T.True(Lock.IsNone(), "no hero: the lock is left empty");
	T.EqualStr(LPH::LockSearchText(NoHero), "no hero", "no hero: the line");

	FLPH_LockSearch Nothing;
	Nothing.bHero = true;
	T.True(!LPH::PickLock(Nothing, Lock), "nothing held, nothing near: no lock");
	T.EqualStr(LPH::LockSearchText(Nothing), "abilities: none; near: none", "the line of nothing");

	// The chest the hero opens (the line as the log of 01.12.2026 has it, with one more object nearby): its lock, even with
	// another lock nearer.
	FLPH_LockSearch Chest;
	Chest.bHero = true;
	Chest.Held.Add(LPHTests_Held(n"GA_Human_OpenContainer", false, n"Interactive_Chest_Raven_105", true, n"OC_Chest_Raven_Lock"));
	Chest.Near.Add(LPHTests_Near(n"Interactive_Chest_Other", n"Other_Lock", 30.0));
	Chest.Near.Add(LPHTests_Near(n"Interactive_Chest_Raven_105", n"OC_Chest_Raven_Lock", 90.4));
	T.True(LPH::HeldDecides(Chest.Held), "(the ability decides)");
	T.True(LPH::PickLock(Chest, Lock), "a held chest with a lock");
	T.EqualStr(Lock.ToString(), "OC_Chest_Raven_Lock", "its lock, not the nearer one");
	T.EqualStr(LPH::LockSearchText(Chest), "abilities: GA_Human_OpenContainer (ended false, Interactive_Chest_Raven_105, lock OC_Chest_Raven_Lock); near: Interactive_Chest_Other (lock Other_Lock, 30 cm); Interactive_Chest_Raven_105 (lock OC_Chest_Raven_Lock, 90 cm);",
		"the line");

	// An ended ability and one that holds no interactive object are no choice: the nearest object with a lock, of two at
	// the same distance the later one.
	FLPH_LockSearch Fallback;
	Fallback.bHero = true;
	Fallback.Held.Add(LPHTests_Held(n"GA_Human_OpenContainer", true, n"Interactive_Chest_Old", true, n"Old_Lock"));
	Fallback.Held.Add(LPHTests_Held(n"GA_Human_Talk", false, n"NPC_Diego", false, NAME_None));
	Fallback.Near.Add(LPHTests_Near(n"Interactive_Door_Far", n"Far_Lock", 250.0));
	Fallback.Near.Add(LPHTests_Near(n"Interactive_Door_A", n"A_Lock", 120.0));
	Fallback.Near.Add(LPHTests_Near(n"Interactive_Door_B", n"B_Lock", 120.0));
	T.True(!LPH::HeldDecides(Fallback.Held), "(no ability decides)");
	T.True(LPH::PickLock(Fallback, Lock), "the fallback finds a lock");
	T.EqualStr(Lock.ToString(), "B_Lock", "the nearest, of equal distances the later one");
	T.EqualStr(LPH::LockSearchText(Fallback), "abilities: GA_Human_OpenContainer (ended true, Interactive_Chest_Old, lock Old_Lock); GA_Human_Talk (ended false, NPC_Diego, lock None); near: Interactive_Door_Far (lock Far_Lock, 250 cm); Interactive_Door_A (lock A_Lock, 120 cm); Interactive_Door_B (lock B_Lock, 120 cm);",
		"the line with ended and other abilities");
	FLPH_LockSearch Beyond;
	Beyond.bHero = true;
	Beyond.Near.Add(LPHTests_Near(n"Interactive_Door_Far", n"Far_Lock", LPH::LockSearchCm + 1.0));
	T.True(!LPH::PickLock(Beyond, Lock), "an object beyond LockSearchCm is not taken");

	// A held object without a lock (a chest that is not locked): no lock, and no fallback to one nearby.
	FLPH_LockSearch Unlocked;
	Unlocked.bHero = true;
	Unlocked.Held.Add(LPHTests_Held(n"GA_Human_OpenContainer", false, n"Interactive_Chest_Open", true, NAME_None));
	Unlocked.Near.Add(LPHTests_Near(n"Interactive_Chest_Other", n"Other_Lock", 50.0));
	T.True(LPH::HeldDecides(Unlocked.Held), "(the ability decides)");
	T.True(!LPH::PickLock(Unlocked, Lock), "a held object without a lock: no lock");
	T.True(Lock.IsNone(), "and not the one nearby");

	// An object without a lock held first, one with a lock after it: the lock.
	FLPH_LockSearch Later;
	Later.bHero = true;
	Later.Held.Add(LPHTests_Held(n"GA_Human_OpenContainer", false, n"Interactive_Chest_Open", true, NAME_None));
	Later.Held.Add(LPHTests_Held(n"GA_Human_OpenDoor", false, n"Interactive_Door_Locked", true, n"Door_Lock"));
	T.True(LPH::PickLock(Later, Lock), "a later held object with a lock");
	T.EqualStr(Lock.ToString(), "Door_Lock", "its lock");
}
