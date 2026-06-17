#!/bin/bash
# Run the PickWise backend
# Usage: ./run.sh

cd "$(dirname "$0")"

# Create .env from example if it doesn't exist
if [ ! -f .env ]; then
    cp .env.example .env
    echo "⚠️  Created .env from .env.example — add your ANTHROPIC_API_KEY!"
    echo ""
fi

# Install dependencies
python3 -m pip install -r requirements.txt --quiet

# Run server
echo "🚀 Starting PickWise backend on http://localhost:8000"
echo "📖 API docs at http://localhost:8000/docs"
python3 main.py
