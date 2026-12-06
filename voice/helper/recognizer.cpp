// SPDX-FileCopyrightText: 2026 ccontino84
// SPDX-License-Identifier: LGPL-2.1-or-later

#include "recognizer.h"

#include "common.h"

#include <sherpa-onnx/c-api/c-api.h>

#include <cstring>

namespace voice {

Recognizer::~Recognizer()
{
    if (m_recognizer)
        SherpaOnnxDestroyOfflineRecognizer(m_recognizer);
}

bool Recognizer::load(const std::string &dir, int threads)
{
    SherpaOnnxOfflineRecognizerConfig config;
    std::memset(&config, 0, sizeof(config));
    const std::string encoder = dir + "/encoder.int8.onnx";
    const std::string decoder = dir + "/decoder.int8.onnx";
    const std::string joiner = dir + "/joiner.int8.onnx";
    const std::string tokens = dir + "/tokens.txt";
    config.feat_config.sample_rate = Rate;
    config.feat_config.feature_dim = 80;
    config.model_config.transducer.encoder = encoder.c_str();
    config.model_config.transducer.decoder = decoder.c_str();
    config.model_config.transducer.joiner = joiner.c_str();
    config.model_config.tokens = tokens.c_str();
    config.model_config.num_threads = threads;
    config.model_config.provider = "cpu";
    config.model_config.model_type = "nemo_transducer";
    config.decoding_method = "greedy_search";
    m_recognizer = SherpaOnnxCreateOfflineRecognizer(&config);
    return m_recognizer != nullptr;
}

std::vector<Recognizer::Token> Recognizer::tokens(const float *samples, int n)
{
    std::vector<Token> out;
    if (!m_recognizer || n <= 0)
        return out;
    const SherpaOnnxOfflineStream *stream = SherpaOnnxCreateOfflineStream(m_recognizer);
    SherpaOnnxAcceptWaveformOffline(stream, Rate, samples, n);
    SherpaOnnxDecodeOfflineStream(m_recognizer, stream);
    if (const SherpaOnnxOfflineRecognizerResult *r = SherpaOnnxGetOfflineStreamResult(stream)) {
        for (int i = 0; i < r->count; ++i)
            out.push_back({r->tokens_arr[i], r->timestamps ? r->timestamps[i] : 0.0f});
        SherpaOnnxDestroyOfflineRecognizerResult(r);
    }
    SherpaOnnxDestroyOfflineStream(stream);
    return out;
}

} // namespace voice
