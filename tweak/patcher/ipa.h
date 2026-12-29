#pragma once
#include <string>

// Writes `app` (a folder named X.app) as Payload/X.app into a new IPA, file by file, so that nothing large is in memory. Links stay links, and
// programs keep the right to run. Throws std::runtime_error.
void encore_write_ipa(const std::string &app, const std::string &ipa);
