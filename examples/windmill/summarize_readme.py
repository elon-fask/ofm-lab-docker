# Windmill script starter: summarize a GitHub README with the local OFM model.
#
# Import: Windmill UI -> Scripts -> New script -> paste this (language Python).
# Secret: Settings -> Secrets -> add OFM_API_KEY = forwardKey from
# ../ofm-docker/data/settings.json. Schedule it from the script's Schedules tab
# (cron, e.g. every 6 hours).

import os
import requests

OFM_URL = "http://host.docker.internal:18900/v1/chat/completions"
MODEL = "deepseek-v4.1-flash-free"


def main(
    url: str = "https://raw.githubusercontent.com/Ebony-Vinyl/dsh-our-free-model/main/README.md",
    model: str = MODEL,
) -> str:
    api_key = os.environ.get("OFM_API_KEY", "")
    readme = requests.get(url, timeout=30).text

    resp = requests.post(
        OFM_URL,
        headers={"Authorization": f"Bearer {api_key}"},
        json={
            "model": model,
            "stream": False,
            "messages": [
                {
                    "role": "user",
                    "content": "Summarize this README in 5 bullet points for a developer:\n\n" + readme,
                }
            ],
        },
        timeout=120,
    )
    resp.raise_for_status()
    return resp.json()["choices"][0]["message"]["content"]
