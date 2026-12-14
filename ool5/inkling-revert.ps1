# Off switch: puts the ool5 lane back on the model it was tuned for.
[Environment]::SetEnvironmentVariable('OL_MODEL','hf.co/bartowski/OpenUncensored_Qwen4-35B-A3B-Uncensored-GGUF:Q2_K','User')
[Environment]::SetEnvironmentVariable('OL_LLAMA_JSON','','User')
[Environment]::SetEnvironmentVariable('OL_LLAMA_MODEL','F:\backup\windowsapps\installed\ollama\models\blobs\sha256-8821e1198a55f978f5daf140220c684e2c553bb5e99ae2d7a4b766784cb1e7b5','User')
[Environment]::SetEnvironmentVariable('OL_LLAMA_CFG','F:\backup\AI\aireb-tools\ool4-llama-fast65k.json','User')
'Lane back on the Qwen model. Open a NEW PowerShell window, then run ool5.'
