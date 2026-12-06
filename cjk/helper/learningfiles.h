// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later
#pragma once

// The Chinese helper's learning folder: written by the helper only; the
// settings read the count and delete all three, then the keyboard sends
// reload-learning.
namespace LearningFiles {

const char *const History = "user.history";
const char *const Dict = "user.dict";
// The number of sentences remembered, for the settings.
const char *const Count = "count";
const char *const All[] = {History, Dict, Count};

} // namespace LearningFiles
