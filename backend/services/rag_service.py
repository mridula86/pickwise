"""
RAG service using ChromaDB for vector storage and retrieval.
Stores candidate profile embeddings to enable pattern-based analysis.
"""
import os

# The embedding model is already cached locally after first run. Without
# this, huggingface_hub does a HEAD request per file to check for updates
# on every startup — if that network path is unreachable it burns minutes
# retrying with backoff before falling back to the cache anyway.
os.environ.setdefault("HF_HUB_OFFLINE", "1")
# Silences a version-mismatch crash in chromadb's telemetry client
# ("capture() takes 1 positional argument but 3 were given") — harmless
# but noisy, and we don't want anonymized usage data sent anyway.
os.environ.setdefault("ANONYMIZED_TELEMETRY", "False")

import chromadb
from chromadb.utils import embedding_functions
from typing import Optional, List
from utils.config import settings

# Use sentence-transformers for local embeddings (no extra API cost)
_ef = embedding_functions.SentenceTransformerEmbeddingFunction(
    model_name="all-MiniLM-L6-v2"
)

_client = chromadb.PersistentClient(path=settings.chroma_dir)


def _get_collection(job_id: str):
    """Get or create a ChromaDB collection for a specific job."""
    # Sanitize job_id for ChromaDB collection name
    name = f"job_{job_id.replace('-', '_')}"
    return _client.get_or_create_collection(
        name=name,
        embedding_function=_ef,
        metadata={"hnsw:space": "cosine"}
    )


def index_candidate(candidate_id: str, job_id: str, text_chunks: List[str], metadata: dict) -> None:
    """Index candidate's resume chunks into the job's collection."""
    collection = _get_collection(job_id)
    ids = [f"{candidate_id}_chunk_{i}" for i in range(len(text_chunks))]
    metadatas = [{**metadata, "candidate_id": candidate_id, "chunk_index": i}
                 for i in range(len(text_chunks))]
    # Upsert to avoid duplicates on re-analysis
    collection.upsert(ids=ids, documents=text_chunks, metadatas=metadatas)


def retrieve_similar_context(
    query_text: str,
    job_id: str,
    exclude_candidate_id: Optional[str] = None,
    n_results: int = 5
) -> str:
    """Retrieve similar candidate snippets to enrich RAG context."""
    collection = _get_collection(job_id)
    count = collection.count()
    if count == 0:
        return ""

    where = {"candidate_id": {"$ne": exclude_candidate_id}} if exclude_candidate_id else None

    try:
        results = collection.query(
            query_texts=[query_text],
            n_results=min(n_results, count),
            where=where,
            include=["documents", "metadatas", "distances"]
        )
        if not results["documents"] or not results["documents"][0]:
            return ""

        snippets = []
        for doc, meta, dist in zip(
            results["documents"][0],
            results["metadatas"][0],
            results["distances"][0]
        ):
            relevance = 1 - dist  # cosine similarity
            if relevance > 0.3:
                name = meta.get("candidate_name", "Anonymous")
                snippets.append(f"[From similar candidate '{name}' - relevance {relevance:.2f}]: {doc[:200]}")

        return "\n".join(snippets) if snippets else ""
    except Exception:
        return ""


def chunk_text(text: str, chunk_size: int = 500, overlap: int = 50) -> List[str]:
    """Split resume text into overlapping chunks for better retrieval."""
    words = text.split()
    chunks = []
    for i in range(0, len(words), chunk_size - overlap):
        chunk = " ".join(words[i:i + chunk_size])
        if chunk.strip():
            chunks.append(chunk)
    return chunks if chunks else [text]


def delete_candidate_vectors(candidate_id: str, job_id: str) -> None:
    """Remove a candidate's vectors (e.g., on candidate deletion)."""
    try:
        collection = _get_collection(job_id)
        collection.delete(where={"candidate_id": candidate_id})
    except Exception:
        pass
