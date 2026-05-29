import os
import wave
import base64
import time
from google import genai
from google.genai import types

# 1. SETUP
API_KEY = "AIzaSyDpCuAaiAdJ3PVie7sB55sYB83G1aPSIzc"
client = genai.Client(api_key=API_KEY)

# 2. DATA (Paste your 320 stories here)
# Example of the format you should use for your stories:
polish_stories = [
    #"[storyteller][happy] Witajcie w naszej pierwszej bajce! [laughs] [long pause] Dawno, dawno temu...",
    "[storyteller][gentle] Czy słyszysz ten szelest w trawie? [short pause] To mały jeżyk idzie spać.",
    # ... add all 320 stories here
]


def save_wav_with_header(filename, data_bytes):
    """Encapsulates raw PCM into a standard WAV container."""
    # Gemini 3.1 Flash TTS defaults: 24000Hz, Mono, 16-bit
    with wave.open(filename, 'wb') as wav_file:
        wav_file.setnchannels(1)      # Mono
        wav_file.setsampwidth(2)      # 16-bit (2 bytes)
        wav_file.setframerate(24000)  # 24kHz
        wav_file.writeframes(data_bytes)

def generate_stories():
    if not os.path.exists("output_audio"):
        os.makedirs("output_audio")

    for i, story_text in enumerate(polish_stories):
        filename = f"output_audio/story_{i+1:03d}.wav"
        
        # Optimization: Skip if already done
        if os.path.exists(filename) and os.path.getsize(filename) > 44:
            print(f"Skipping {filename}...")
            continue

        print(f"Processing story {i+1}...")

        try:
            response = client.models.generate_content(
                model="gemini-3.1-flash-tts-preview",
                contents=story_text,
                config=types.GenerateContentConfig(
                    response_modalities=["AUDIO"],
                    speech_config=types.SpeechConfig(
                        voice_config=types.VoiceConfig(
                            prebuilt_voice_config=types.PrebuiltVoiceConfig(
                                voice_name='Kore'
                            )
                        )
                    )
                )
            )

            # Find the audio part
            raw_part = None
            if response.candidates and response.candidates[0].content.parts:
                for part in response.candidates[0].content.parts:
                    if part.inline_data:
                        raw_part = part.inline_data.data
                        break

            if raw_part:
                # IMPORTANT: Decode from base64 string to actual binary bytes
                # If it's already bytes, it stays bytes.
                actual_bytes = base64.b64decode(raw_part) if isinstance(raw_part, str) else raw_part
                
                save_wav_with_header(filename, actual_bytes)
                print(f"✅ Saved: {filename} ({os.path.getsize(filename)} bytes)")
                
                # Small 1-second breather to keep the connection stable
                time.sleep(1)
            else:
                print(f"❌ No audio found for story {i+1}")

        except Exception as e:
            print(f"⚠️ Failed at story {i+1}: {e}")
            if "429" in str(e):
                print("Quota hit, waiting 60s...")
                time.sleep(60)

if __name__ == "__main__":
    generate_stories()