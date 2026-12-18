; These functions and labels are related maintenance of the wordlist

ReadWordList()
{
   global g_ScriptTitle
   global g_WordListDB
   
   WordlistFileName = wordlist.txt
   
   Wordlist = %A_ScriptDir%\%WordlistFileName%
   
   MaybeFixFileEncoding(Wordlist,"UTF-8")

   g_WordListDB := DBA.DataBaseFactory.OpenDataBase("SQLite", A_ScriptDir . "\WordlistLearned.db" )
   
   if !g_WordListDB
   {
      msgbox Problem opening database '%A_ScriptDir%\WordlistLearned.db' - fatal error...
      exitapp
   }
	
   g_WordListDB.Query("PRAGMA journal_mode = TRUNCATE;")
   
   DatabaseRebuilt := MaybeConvertDatabase()
   
   ; Suggestions come only from the wordlist, so words learned by earlier versions are dropped
   g_WordListDB.Query("DELETE FROM Words WHERE count IS NOT NULL;")
         
   FileGetSize, WordlistSize, %Wordlist%
   FileGetTime, WordlistModified, %Wordlist%, M
   FormatTime, WordlistModified, %WordlistModified%, yyyy-MM-dd HH:mm:ss
   
   if (!DatabaseRebuilt) {
      WordlistsTable := g_WordListDB.Query("SELECT wordlistmodified, wordlistsize FROM Wordlists WHERE wordlist = '" . WordlistFileName . "';")
      
      LoadWordlist := "Insert"
      
      For each, row in WordlistsTable.Rows
      {
         WordlistLastModified := row[1]
         WordlistLastSize := row[2]
         
         if (WordlistSize != WordlistLastSize || WordlistModified != WordlistLastModified) {
            LoadWordlist := "Update"
            Progress, M, Please wait..., Cleaning wordlist, %g_ScriptTitle%
            g_WordListDB.Query("DELETE FROM Words;")
            Progress, Off
         } else {
            LoadWordlist =
         }
      }
   } else {
      LoadWordlist := "Insert"
   }
   
   if (LoadWordlist) {
      Progress, M, Please wait..., Loading wordlist, %g_ScriptTitle%
      g_WordListDB.BeginTransaction()
      ;reads list of words from file 
      FileRead, ParseWords, %Wordlist%
      Loop, Parse, ParseWords, `n, `r
      {
         ParseWordsCount++
      }
      Loop, Parse, ParseWords, `n, `r
      {
         ParseWordsSubCount++
         ProgressPercent := Round(ParseWordsSubCount/ParseWordsCount * 100)
         if (ProgressPercent <> OldProgressPercent)
         {
            Progress, %ProgressPercent%
            OldProgressPercent := ProgressPercent
         }
         ; old wordlists keep learned words below this marker
         IfEqual, A_LoopField, `;LEARNEDWORDS`;
            break
         AddWordToList(A_LoopField)
      }
      ParseWords =
      g_WordListDB.EndTransaction()
      Progress, Off
      
      if (LoadWordlist == "Update") {
         g_WordListDB.Query("UPDATE wordlists SET wordlistmodified = '" . WordlistModified . "', wordlistsize = '" . WordlistSize . "' WHERE wordlist = '" . WordlistFileName . "';")
      } else {
         g_WordListDB.Query("INSERT INTO Wordlists (wordlist, wordlistmodified, wordlistsize) VALUES ('" . WordlistFileName . "','" . WordlistModified . "','" . WordlistSize . "');")
      }
      
   }
   
   if (DatabaseRebuilt)
   {
      g_WordListDB.Query("INSERT INTO LastState VALUES ('tableConverted','1',NULL);")
   }

   Return
}

;------------------------------------------------------------------------

AddWordToList(AddWord)
{
   ;AddWord = a line of the wordlist: word, optionally followed by |d|description and/or |r|replacement
   global g_WordListDB
   
   StringSplit, SplitAddWord, AddWord, |
   
   IfEqual, SplitAddWord2, D
   {
      AddWordDescription := SplitAddWord3
      AddWord := SplitAddWord1
      IfEqual, SplitAddWord4, R
      {
         AddWordReplacement := SplitAddWord5
      }
   } else IfEqual, SplitAddword2, R
   {
      AddWordReplacement := SplitAddWord3
      AddWord := SplitAddWord1
      IfEqual, SplitAddWord4, D
      {
         AddWordDescription := SplitAddWord5
      }
   }
         
   if !(CheckValid(AddWord))
      return
   
   TransformWord(AddWord, AddWordReplacement, AddWordDescription, AddWordTransformed, AddWordIndexTransformed, AddWordReplacementTransformed, AddWordDescriptionTransformed)

   if (AddWordReplacement)
   {
      WordReplacementQuery := "'" . AddWordReplacementTransformed . "'"
   } else {
      WordReplacementQuery := "''"
   }
   
   if (AddWordDescription)
   {
      WordDescriptionQuery := "'" . AddWordDescriptionTransformed . "'"
   } else {
      WordDescriptionQuery := "NULL"
   }
   g_WordListDB.Query("INSERT INTO words (wordindexed, word, worddescription, wordreplacement) VALUES ('" . AddWordIndexTransformed . "','" . AddWordTransformed . "'," . WordDescriptionQuery . "," . WordReplacementQuery . ");")
   
   Return
}

CheckValid(Word)
{
   
   Ifequal, Word,  ;If we have no word to add, skip out.
      Return
            
   if Word is space ;If Word is only whitespace, skip out.
      Return
   
   if ( Substr(Word,1,1) = ";" ) ;If first char is ";", clear word and skip out.
   {
      Return
   }
   
   IF ( StrLen(Word) <= prefs_Length ) ; don't add the word if it's not longer than the minimum length
   {
      Return
   }
   
   Return, 1
}

TransformWord(AddWord, AddWordReplacement, AddWordDescription, ByRef AddWordTransformed, ByRef AddWordIndexTransformed, ByRef AddWordReplacementTransformed, ByRef AddWordDescriptionTransformed)
{
   AddWordIndex := AddWord
   
   ; normalize accented characters
   AddWordIndex := StrUnmark(AddWordIndex)
   
   StringUpper, AddWordIndex, AddWordIndex
   
   StringReplace, AddWordTransformed, AddWord, ', '', All
   StringReplace, AddWordIndexTransformed, AddWordIndex, ', '', All
   if (AddWordReplacement) {
      StringReplace, AddWordReplacementTransformed, AddWordReplacement, ', '', All
   }
   if (AddWordDescription) {
      StringReplace, AddWordDescriptionTransformed, AddWordDescription, ', '', All
   }
}

;------------------------------------------------------------------------

; Removes marks from letters.  Requires Windows Vista or later.
; Code by Lexikos, based on MS documentation
StrUnmark(string) {
   global g_OSVersion
   global g_NormalizationKD
   if (g_OSVersion < 6.0)
   {
      return string
   }
   
   len := DllCall("Normaliz.dll\NormalizeString", "int", g_NormalizationKD, "wstr", string, "int", StrLen(string), "ptr", 0, "int", 0)  ; Get *estimated* required buffer size.
   Loop {
      VarSetCapacity(buf, len * 2)
      len := DllCall("Normaliz.dll\NormalizeString", "int", g_NormalizationKD, "wstr", string, "int", StrLen(string), "ptr", &buf, "int", len)
      if len >= 0
         break
      if (A_LastError != 122) ; ERROR_INSUFFICIENT_BUFFER
         return string
      len *= -1  ; This is the new estimate.
   }
   ; Remove combining marks and return result.
   string := RegExReplace(StrGet(&buf, len, "UTF-16"), "\pM")
   
   StringReplace, string, string, æ, ae, All
   StringReplace, string, string, Æ, AE, All
   StringReplace, string, string, œ, oe, All
   StringReplace, string, string, Œ, OE, All
   StringReplace, string, string, ß, ss, All   
   
   return, string  
   
}