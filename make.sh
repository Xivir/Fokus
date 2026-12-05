#!/bin/sh
# Bygger om FilterScript.swift från filter.js
cd "$(dirname "$0")"
{ echo '// Genererad från filter.js. Ändra i filter.js och kör make.sh igen (eller redigera här direkt).'
  echo 'enum FilterScript {'; echo '    static let source = #"""'; cat filter.js; echo '"""#'; echo '}'; } > Fokus/FilterScript.swift
echo "FilterScript.swift uppdaterad"
