# Adhkar data licence and attribution

`assets/data/adhkar.json` contains 49 adhkar across 7 sections. 45 of them are
taken from [Kingaoi/Hisn](https://github.com/Kingaoi/Hisn) (`src/data.ts`, MIT
licensed); 4 additional entries (`s-9`, `s-10`, `ap-5`, `ap-6`) are maintained
locally in this repository. Fields were mapped as: section title → `category`,
`count` → `repeatCount`, `source` → `source`, `virtue` → `virtue` (nullable).
The source's optional `note` field is not stored because the app's Adhkar table
has no matching column.

The upstream licence, reproduced verbatim:

## MIT License

Copyright (c) 2026 Kingaoi

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
