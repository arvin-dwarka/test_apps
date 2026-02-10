#!/bin/bash
# Setup script: pulls required Ollama models for BMO Agent.
# Usage: bash scripts/setup_ollama_models.sh

set -e

echo "🎮 BMO Setup — Pulling Ollama models..."
echo ""

# Check if Ollama is installed
if ! command -v ollama &> /dev/null; then
    echo "❌ Ollama is not installed."
    echo "   Install it from: https://ollama.com"
    exit 1
fi

# Check if Ollama is running
if ! ollama list &> /dev/null 2>&1; then
    echo "❌ Ollama is not running."
    echo "   Start it with: ollama serve"
    exit 1
fi

echo "📦 Pulling text model (llama3.1:8b)..."
ollama pull llama3.1:8b

echo ""
echo "📦 Pulling vision model (moondream:latest)..."
ollama pull moondream:latest

echo ""
echo "✅ All models pulled successfully!"
echo ""
echo "Installed models:"
ollama list
echo ""
echo "🎮 BMO is ready! Run: python main.py"
