#pragma once

#include <string>
#include <vector>
#include <utility>

namespace gemini_cpp {

struct Attachment {
    std::string filename;
    std::string mime_type;
    std::string base64_data;
    bool is_image = false;
};

struct ChatMessage {
    std::string role; // "user" or "model"
    std::string text;
    std::vector<Attachment> attachments;
};

class GeminiClientCore {
public:
    GeminiClientCore();

    void set_api_key(const std::string& key);
    std::string api_key() const;

    void set_model(const std::string& model_id);
    std::string model() const;

    void set_system_instruction(const std::string& instruction);
    std::string system_instruction() const;

    void clear_history();
    const std::vector<ChatMessage>& history() const;

    void append_user_message(const std::string& text, const std::vector<Attachment>& attachments);
    void append_model_message(const std::string& text);

    // Builds https://generativelanguage.googleapis.com/v1beta/models/<model>:generateContent?key=<key>
    std::string build_endpoint_url() const;

    // Builds JSON request body containing all messages + inline_data attachments
    std::string build_request_json() const;

    // Extracts candidate text or API error message from Gemini REST JSON response
    static std::string parse_response_json(const std::string& raw_json, bool* out_is_error = nullptr);

    // Utilities
    static std::string base64_encode(const unsigned char* data, size_t len);
    static std::string json_escape(const std::string& input);
    static std::string guess_mime_from_filename(const std::string& filename);

private:
    std::string api_key_;
    std::string model_;
    std::string system_instruction_;
    std::vector<ChatMessage> history_;
};

} // namespace gemini_cpp
