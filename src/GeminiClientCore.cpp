#include "GeminiClientCore.hpp"

#include <algorithm>
#include <cctype>
#include <sstream>

namespace gemini_cpp {

namespace {

std::string to_lower_ascii(const std::string& s) {
    std::string out = s;
    for (char& ch : out) {
        ch = static_cast<char>(std::tolower(static_cast<unsigned char>(ch)));
    }
    return out;
}

std::string get_extension_lower(const std::string& filename) {
    size_t pos = filename.find_last_of('.');
    if (pos == std::string::npos || pos + 1 >= filename.size()) {
        return "";
    }
    return to_lower_ascii(filename.substr(pos + 1));
}

// Lightweight JSON string value extractor for a given key inside an object/response
bool extract_json_string_after_key(const std::string& src, size_t search_from, const std::string& key, std::string* out_val, size_t* out_next_pos = nullptr) {
    std::string needle = "\"" + key + "\"";
    size_t kpos = src.find(needle, search_from);
    while (kpos != std::string::npos) {
        size_t colon = src.find(':', kpos + needle.size());
        if (colon != std::string::npos) {
            size_t q1 = src.find('"', colon + 1);
            if (q1 != std::string::npos) {
                std::string val;
                size_t i = q1 + 1;
                bool escaped = false;
                while (i < src.size()) {
                    char c = src[i];
                    if (escaped) {
                        switch (c) {
                            case 'n': val.push_back('\n'); break;
                            case 'r': val.push_back('\r'); break;
                            case 't': val.push_back('\t'); break;
                            case '\\': val.push_back('\\'); break;
                            case '"': val.push_back('"'); break;
                            case '/': val.push_back('/'); break;
                            default: val.push_back(c); break;
                        }
                        escaped = false;
                    } else if (c == '\\') {
                        escaped = true;
                    } else if (c == '"') {
                        if (out_val) *out_val = val;
                        if (out_next_pos) *out_next_pos = i + 1;
                        return true;
                    } else {
                        val.push_back(c);
                    }
                    ++i;
                }
            }
        }
        kpos = src.find(needle, kpos + needle.size());
    }
    return false;
}

} // namespace

GeminiClientCore::GeminiClientCore()
    : api_key_(""),
      model_("gemini-flash-lite-latest"),
      system_instruction_("") {}

void GeminiClientCore::set_api_key(const std::string& key) {
    api_key_ = key;
}

std::string GeminiClientCore::api_key() const {
    return api_key_;
}

void GeminiClientCore::set_model(const std::string& model_id) {
    if (!model_id.empty()) {
        model_ = model_id;
    }
}

std::string GeminiClientCore::model() const {
    return model_;
}

void GeminiClientCore::set_system_instruction(const std::string& instruction) {
    system_instruction_ = instruction;
}

std::string GeminiClientCore::system_instruction() const {
    return system_instruction_;
}

void GeminiClientCore::clear_history() {
    history_.clear();
}

const std::vector<ChatMessage>& GeminiClientCore::history() const {
    return history_;
}

void GeminiClientCore::append_user_message(const std::string& text, const std::vector<Attachment>& attachments) {
    ChatMessage msg;
    msg.role = "user";
    msg.text = text;
    msg.attachments = attachments;
    history_.push_back(std::move(msg));
}

void GeminiClientCore::append_model_message(const std::string& text) {
    ChatMessage msg;
    msg.role = "model";
    msg.text = text;
    history_.push_back(std::move(msg));
}

std::string GeminiClientCore::build_endpoint_url() const {
    return "https://generativelanguage.googleapis.com/v1beta/models/" +
           model_ + ":generateContent?key=" + api_key_;
}

std::string GeminiClientCore::json_escape(const std::string& input) {
    std::ostringstream oss;
    for (unsigned char c : input) {
        switch (c) {
            case '"':  oss << "\\\""; break;
            case '\\': oss << "\\\\"; break;
            case '\b': oss << "\\b"; break;
            case '\f': oss << "\\f"; break;
            case '\n': oss << "\\n"; break;
            case '\r': oss << "\\r"; break;
            case '\t': oss << "\\t"; break;
            default:
                if (c < 0x20) {
                    char buf[8];
                    snprintf(buf, sizeof(buf), "\\u%04x", c);
                    oss << buf;
                } else {
                    oss << static_cast<char>(c);
                }
                break;
        }
    }
    return oss.str();
}

std::string GeminiClientCore::base64_encode(const unsigned char* data, size_t len) {
    static const char kTable[] =
        "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    std::string out;
    out.reserve(((len + 2) / 3) * 4);

    size_t i = 0;
    while (i + 2 < len) {
        unsigned int n = (static_cast<unsigned int>(data[i]) << 16) |
                         (static_cast<unsigned int>(data[i + 1]) << 8) |
                         (static_cast<unsigned int>(data[i + 2]));
        out.push_back(kTable[(n >> 18) & 0x3F]);
        out.push_back(kTable[(n >> 12) & 0x3F]);
        out.push_back(kTable[(n >> 6) & 0x3F]);
        out.push_back(kTable[n & 0x3F]);
        i += 3;
    }

    if (i + 1 == len) {
        unsigned int n = static_cast<unsigned int>(data[i]) << 16;
        out.push_back(kTable[(n >> 18) & 0x3F]);
        out.push_back(kTable[(n >> 12) & 0x3F]);
        out.push_back('=');
        out.push_back('=');
    } else if (i + 2 == len) {
        unsigned int n = (static_cast<unsigned int>(data[i]) << 16) |
                         (static_cast<unsigned int>(data[i + 1]) << 8);
        out.push_back(kTable[(n >> 18) & 0x3F]);
        out.push_back(kTable[(n >> 12) & 0x3F]);
        out.push_back(kTable[(n >> 6) & 0x3F]);
        out.push_back('=');
    }
    return out;
}

std::string GeminiClientCore::guess_mime_from_filename(const std::string& filename) {
    std::string ext = get_extension_lower(filename);
    if (ext == "jpg" || ext == "jpeg") return "image/jpeg";
    if (ext == "png") return "image/png";
    if (ext == "webp") return "image/webp";
    if (ext == "gif") return "image/gif";
    if (ext == "pdf") return "application/pdf";
    if (ext == "json") return "application/json";
    if (ext == "csv") return "text/csv";
    if (ext == "txt" || ext == "md" || ext == "cpp" || ext == "hpp" || ext == "c" || ext == "h" || ext == "py" || ext == "mm") {
        return "text/plain";
    }
    return "application/octet-stream";
}

std::string GeminiClientCore::build_request_json() const {
    std::ostringstream oss;
    oss << "{";

    if (!system_instruction_.empty()) {
        oss << "\"system_instruction\":{\"parts\":[{\"text\":\""
            << json_escape(system_instruction_) << "\"}]},";
    }

    oss << "\"contents\":[";
    for (size_t m = 0; m < history_.size(); ++m) {
        const ChatMessage& msg = history_[m];
        if (m > 0) oss << ",";
        oss << "{\"role\":\"" << (msg.role == "model" ? "model" : "user") << "\",\"parts\":[";

        bool first_part = true;
        for (const auto& att : msg.attachments) {
            if (!att.base64_data.empty()) {
                if (!first_part) oss << ",";
                first_part = false;
                oss << "{\"inline_data\":{\"mime_type\":\""
                    << json_escape(att.mime_type.empty() ? "application/octet-stream" : att.mime_type)
                    << "\",\"data\":\"" << att.base64_data << "\"}}";
            }
        }

        if (!msg.text.empty()) {
            if (!first_part) oss << ",";
            first_part = false;
            oss << "{\"text\":\"" << json_escape(msg.text) << "\"}";
        } else if (!msg.attachments.empty()) {
            if (!first_part) oss << ",";
            first_part = false;
            oss << "{\"text\":\"Analyze the attached files.\"}";
        }

        oss << "]}";
    }
    oss << "]}";
    return oss.str();
}

std::string GeminiClientCore::parse_response_json(const std::string& raw_json, bool* out_is_error) {
    if (out_is_error) *out_is_error = false;
    if (raw_json.empty()) {
        if (out_is_error) *out_is_error = true;
        return "Empty response from Gemini API.";
    }

    // Check error object first
    size_t err_pos = raw_json.find("\"error\"");
    if (err_pos != std::string::npos) {
        std::string err_msg;
        if (extract_json_string_after_key(raw_json, err_pos, "message", &err_msg)) {
            if (out_is_error) *out_is_error = true;
            return "API Error: " + err_msg;
        }
    }

    // Extract all "text" fields inside candidates
    std::string combined;
    size_t pos = raw_json.find("\"candidates\"");
    if (pos == std::string::npos) pos = 0;

    while (true) {
        std::string piece;
        size_t next_pos = 0;
        if (!extract_json_string_after_key(raw_json, pos, "text", &piece, &next_pos)) {
            break;
        }
        combined += piece;
        pos = next_pos;
    }

    if (combined.empty()) {
        return raw_json;
    }
    return combined;
}

} // namespace gemini_cpp
