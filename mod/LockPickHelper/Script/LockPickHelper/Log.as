// The mod's log: a text file in the game's Saved folder (the release game writes no log of its own). A new file on
// every Open; the lines wait in memory and Flush appends them to the file (EFileWrite::Append of the engine's
// SaveStringToFile). Up to 2.1.0 Flush wrote the whole log again every time, which grew with the log (finding 3 of the
// review of 2.1.0: 2.6 ms a write at 1 MB); reading the file back on every line, as the probe did, is slow too.

namespace LPH
{
	// Real time in milliseconds (works in the main menu too). In this build FDateTime ticks gave 0 and
	// System::GetPlatformTime_Seconds does not compile; Gameplay::GetAccurateRealTime does the job.
	int64 NowMs()
	{
		int Seconds = 0;
		float Partial = 0.0;
		Gameplay::GetAccurateRealTime(Seconds, Partial);
		return int64(Seconds) * 1000 + int(Partial * 1000.0);
	}

	// Line() writes the file itself no more often than this.
	const int LogFlushMs = 250;
}

class ULPH_Log : UObject
{
	// Debug() lines go to the file only when this is on.
	bool bDebug = false;

	FString Path;
	FString Buffer; // the lines that are not in the file yet
	int64 OpenedMs = 0;
	int64 FlushedMs = 0;
	bool bWaiting = false; // Buffer holds lines
	bool bFresh = false; // the file is this Open's own (its empty write went through, or a Flush since): Flush appends

	// Starts a new log file Saved/<FileName>: an empty one replaces an old one with that name, Flush appends to it.
	void Open(FString FileName)
	{
		Path = FPaths::ProjectSavedDir() + FileName;
		Buffer = "";
		bWaiting = false;
		OpenedMs = LPH::NowMs();
		FlushedMs = OpenedMs;
		bFresh = FFileHelper::SaveStringToFile("", Path, FFileHelper::EEncodingOptions::ForceUTF8WithoutBOM);
	}

	// One line, stamped with the milliseconds since Open. The file is written at most once per LPH::LogFlushMs here;
	// whoever ends a session calls Flush so that the last lines are not left in memory.
	void Line(FString Text)
	{
		if (Path.IsEmpty())
			return;
		int64 Now = LPH::NowMs();
		Buffer += f"[{Now - OpenedMs}] {Text}\n";
		bWaiting = true;
		if (Now - FlushedMs >= LPH::LogFlushMs)
			Flush();
	}

	// Writes the file when lines wait and LPH::LogFlushMs has passed since the last write: the glue calls it every frame,
	// so that a line reaches the file soon even when no other line follows it (a crash loses at most that much).
	void FlushIfDue()
	{
		if (bWaiting && LPH::NowMs() - FlushedMs >= LPH::LogFlushMs)
			Flush();
	}

	// A line for the report-a-bug log, only with bDebug.
	void Debug(FString Text)
	{
		if (bDebug)
			Line(Text);
	}

	// Appends the lines that wait to the file now, as UTF-8 without a byte order mark (the default wrote UTF-16 as soon as
	// a line had Cyrillic). Lines the file did not take stay in memory for the next Flush. While the file is not this
	// Open's own (Open could not empty it: another program held it), the lines, then every line since Open, replace it
	// instead, so that a log never holds two runs of the game (the review of 2.1.1, L2).
	void Flush()
	{
		if (Path.IsEmpty())
			return;
		FlushedMs = LPH::NowMs();
		if (!bWaiting)
			return;
		uint32 Flags = uint32(EFileWrite::None);
		if (bFresh)
			Flags = uint32(EFileWrite::Append);
		if (!FFileHelper::SaveStringToFile(Buffer, Path, FFileHelper::EEncodingOptions::ForceUTF8WithoutBOM, Flags))
			return;
		bFresh = true;
		Buffer = "";
		bWaiting = false;
	}
}
