; These functions load wordlist.txt into memory and prepare words for lookup

ReadWordList()
{
   global g_WordList
   
   Wordlist = %A_ScriptDir%\wordlist.txt
   
   MaybeFixFileEncoding(Wordlist,"UTF-8")
   
   FileRead, ParseWords, %Wordlist%
   
   ; g_WordList holds one entry per line, in wordlist order: lookup form, word, description, replacement
   g_WordList := "`n"
   Loop, Parse, ParseWords, `n, `r
   {
      ; old wordlists keep learned words below this marker
      IfEqual, A_LoopField, `;LEARNEDWORDS`;
         break
      AddWordToList(A_LoopField)
   }
}

;------------------------------------------------------------------------

AddWordToList(AddWord)
{
   ;AddWord = a line of the wordlist: word, optionally followed by |d|description and/or |r|replacement
   global g_DelimiterChar
   global g_WordList
   
   if ( Substr(AddWord,1,1) = ";" ) ;If first char is ";", the line is a comment.
      Return
   
   IfInString, AddWord, |
   {
      StringSplit, SplitAddWord, AddWord, |
      
      IfEqual, SplitAddWord2, D
      {
         AddWordDescription := SplitAddWord3
         AddWord := SplitAddWord1
         IfEqual, SplitAddWord4, R
            AddWordReplacement := SplitAddWord5
      } else IfEqual, SplitAddWord2, R
      {
         AddWordReplacement := SplitAddWord3
         AddWord := SplitAddWord1
         IfEqual, SplitAddWord4, D
            AddWordDescription := SplitAddWord5
      }
   }
   
   if AddWord is space ;If the word is empty or only whitespace, skip out.
      Return
   
   g_WordList .= LookupForm(AddWord) . g_DelimiterChar . AddWord . g_DelimiterChar . AddWordDescription . g_DelimiterChar . AddWordReplacement . "`n"
}

; Uppercase without accents, so typing matches words regardless of case and accents
LookupForm(Word)
{
   Word := StrUnmark(Word)
   StringUpper, Word, Word
   Return, Word
}

;------------------------------------------------------------------------

; Removes marks from letters.  Requires Windows Vista or later.
; Code by Lexikos, based on MS documentation
StrUnmark(string) {
   global g_OSVersion
   global g_NormalizationKD
   if (g_OSVersion < 6.0 || !RegExMatch(string, "[^\x00-\x7F]"))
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
   
   ; Character codes keep these replacements independent of the system code page
   string := RegExReplace(string, "\x{E6}", "ae")
   string := RegExReplace(string, "\x{C6}", "AE")
   string := RegExReplace(string, "\x{153}", "oe")
   string := RegExReplace(string, "\x{152}", "OE")
   string := RegExReplace(string, "\x{DF}", "ss")
   
   return, string  
   
}
