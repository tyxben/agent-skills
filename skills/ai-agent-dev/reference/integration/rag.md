# Retrieval-Augmented Generation (RAG)

Building knowledge-enhanced agents with RAG.

## RAG Architecture

```
Query → Embed → Search → Retrieve → Augment → Generate
                  ↓
            Vector Store
            (Documents)
```

---

## Basic RAG Pipeline

```python
from anthropic import Anthropic
import numpy as np

class SimpleRAG:
    def __init__(self, embedding_fn):
        self.client = Anthropic()
        self.embedding_fn = embedding_fn
        self.documents = []
        self.embeddings = []

    def index(self, documents: list[str]):
        """Index documents."""
        for doc in documents:
            embedding = self.embedding_fn(doc)
            self.documents.append(doc)
            self.embeddings.append(embedding)

    def query(self, question: str, top_k: int = 3) -> str:
        # Embed query
        query_embedding = self.embedding_fn(question)

        # Find similar documents
        scores = [
            np.dot(query_embedding, emb) /
            (np.linalg.norm(query_embedding) * np.linalg.norm(emb))
            for emb in self.embeddings
        ]

        top_indices = np.argsort(scores)[-top_k:][::-1]
        relevant_docs = [self.documents[i] for i in top_indices]

        # Generate with context
        context = "\n\n".join(relevant_docs)
        response = self.client.messages.create(
            model="claude-sonnet-4-20250514",
            max_tokens=2048,
            messages=[{
                "role": "user",
                "content": f"""Context:
{context}

Question: {question}

Answer based on the context above."""
            }]
        )

        return response.content[0].text
```

---

## Document Processing

### Chunking Strategies

```python
def chunk_by_size(text: str, chunk_size: int = 500, overlap: int = 50) -> list[str]:
    """Fixed-size chunks with overlap."""
    chunks = []
    start = 0

    while start < len(text):
        end = start + chunk_size
        chunk = text[start:end]
        chunks.append(chunk)
        start = end - overlap

    return chunks

def chunk_by_sentence(text: str, max_sentences: int = 5) -> list[str]:
    """Chunk by sentence boundaries."""
    import re
    sentences = re.split(r'(?<=[.!?])\s+', text)
    chunks = []

    for i in range(0, len(sentences), max_sentences):
        chunk = ' '.join(sentences[i:i + max_sentences])
        chunks.append(chunk)

    return chunks

def chunk_by_semantic(text: str, embedding_fn, threshold: float = 0.8) -> list[str]:
    """Chunk by semantic similarity."""
    sentences = text.split('. ')
    chunks = []
    current_chunk = [sentences[0]]

    for sentence in sentences[1:]:
        current_text = '. '.join(current_chunk)
        current_emb = embedding_fn(current_text)
        sentence_emb = embedding_fn(sentence)

        similarity = np.dot(current_emb, sentence_emb) / (
            np.linalg.norm(current_emb) * np.linalg.norm(sentence_emb)
        )

        if similarity > threshold:
            current_chunk.append(sentence)
        else:
            chunks.append('. '.join(current_chunk))
            current_chunk = [sentence]

    if current_chunk:
        chunks.append('. '.join(current_chunk))

    return chunks
```

### Document Loaders

```python
from pathlib import Path

def load_text(path: str) -> str:
    return Path(path).read_text()

def load_pdf(path: str) -> str:
    import pypdf
    reader = pypdf.PdfReader(path)
    return "\n".join(page.extract_text() for page in reader.pages)

def load_markdown(path: str) -> list[dict]:
    """Load markdown with metadata."""
    import re
    text = Path(path).read_text()

    # Split by headers
    sections = re.split(r'^(#{1,3}\s+.+)$', text, flags=re.MULTILINE)
    chunks = []

    current_header = ""
    for section in sections:
        if section.startswith('#'):
            current_header = section.strip('#').strip()
        elif section.strip():
            chunks.append({
                "content": section.strip(),
                "metadata": {"header": current_header, "source": path}
            })

    return chunks
```

---

## Vector Stores

### In-Memory

```python
class InMemoryVectorStore:
    def __init__(self):
        self.vectors = []
        self.documents = []
        self.metadata = []

    def add(self, embedding: list, document: str, metadata: dict = None):
        self.vectors.append(np.array(embedding))
        self.documents.append(document)
        self.metadata.append(metadata or {})

    def search(self, query_embedding: list, top_k: int = 5) -> list[dict]:
        query_vec = np.array(query_embedding)
        scores = [
            np.dot(query_vec, vec) / (np.linalg.norm(query_vec) * np.linalg.norm(vec))
            for vec in self.vectors
        ]

        top_indices = np.argsort(scores)[-top_k:][::-1]
        return [
            {
                "document": self.documents[i],
                "metadata": self.metadata[i],
                "score": scores[i]
            }
            for i in top_indices
        ]
```

### Chroma

```python
import chromadb

class ChromaStore:
    def __init__(self, collection_name: str):
        self.client = chromadb.Client()
        self.collection = self.client.create_collection(collection_name)

    def add(self, documents: list[str], embeddings: list, metadata: list[dict] = None):
        ids = [str(i) for i in range(len(documents))]
        self.collection.add(
            documents=documents,
            embeddings=embeddings,
            metadatas=metadata,
            ids=ids
        )

    def search(self, query_embedding: list, top_k: int = 5) -> list[dict]:
        results = self.collection.query(
            query_embeddings=[query_embedding],
            n_results=top_k
        )
        return [
            {"document": doc, "metadata": meta}
            for doc, meta in zip(results["documents"][0], results["metadatas"][0])
        ]
```

---

## Advanced RAG Patterns

### Hybrid Search (Dense + Sparse)

```python
class HybridSearch:
    def __init__(self, embedding_fn):
        self.embedding_fn = embedding_fn
        self.documents = []
        self.embeddings = []
        self.bm25 = None  # Sparse index

    def index(self, documents: list[str]):
        from rank_bm25 import BM25Okapi

        self.documents = documents
        self.embeddings = [self.embedding_fn(doc) for doc in documents]

        # Build BM25 index
        tokenized = [doc.lower().split() for doc in documents]
        self.bm25 = BM25Okapi(tokenized)

    def search(self, query: str, top_k: int = 5, alpha: float = 0.5) -> list[str]:
        # Dense search
        query_emb = self.embedding_fn(query)
        dense_scores = [
            np.dot(query_emb, emb) / (np.linalg.norm(query_emb) * np.linalg.norm(emb))
            for emb in self.embeddings
        ]

        # Sparse search (BM25)
        sparse_scores = self.bm25.get_scores(query.lower().split())

        # Normalize and combine
        dense_norm = (np.array(dense_scores) - min(dense_scores)) / (max(dense_scores) - min(dense_scores) + 1e-6)
        sparse_norm = (sparse_scores - min(sparse_scores)) / (max(sparse_scores) - min(sparse_scores) + 1e-6)

        combined = alpha * dense_norm + (1 - alpha) * sparse_norm

        top_indices = np.argsort(combined)[-top_k:][::-1]
        return [self.documents[i] for i in top_indices]
```

### Query Expansion

```python
class QueryExpander:
    def __init__(self, llm):
        self.llm = llm

    def expand(self, query: str, num_variants: int = 3) -> list[str]:
        response = self.llm.invoke(
            f"""Generate {num_variants} alternative phrasings of this query:
"{query}"

Return one per line, no numbering."""
        )

        variants = [query]  # Include original
        variants.extend(response.content.strip().split('\n'))
        return variants

class MultiQueryRAG:
    def __init__(self, rag, expander):
        self.rag = rag
        self.expander = expander

    def query(self, question: str, top_k: int = 5) -> str:
        # Expand query
        queries = self.expander.expand(question)

        # Search with all variants
        all_docs = []
        for q in queries:
            docs = self.rag.search(q, top_k=top_k)
            all_docs.extend(docs)

        # Deduplicate and re-rank
        unique_docs = list(set(all_docs))

        # Generate answer
        return self.rag.generate(question, unique_docs[:top_k])
```

### Re-ranking

```python
class RerankerRAG:
    def __init__(self, retriever, reranker_fn, generator):
        self.retriever = retriever
        self.reranker = reranker_fn
        self.generator = generator

    def query(self, question: str, retrieve_k: int = 20, final_k: int = 5) -> str:
        # Initial retrieval (cast wide net)
        candidates = self.retriever.search(question, top_k=retrieve_k)

        # Re-rank with more powerful model
        scored = []
        for doc in candidates:
            score = self.reranker(question, doc)
            scored.append((score, doc))

        scored.sort(key=lambda x: -x[0])
        top_docs = [doc for _, doc in scored[:final_k]]

        # Generate
        return self.generator(question, top_docs)

# Using cross-encoder for reranking
def cross_encoder_rerank(question: str, document: str) -> float:
    from sentence_transformers import CrossEncoder
    model = CrossEncoder('cross-encoder/ms-marco-MiniLM-L-6-v2')
    return model.predict([(question, document)])[0]
```

---

## RAG Agent

```python
class RAGAgent:
    """Agent with RAG-enhanced knowledge."""

    def __init__(self, rag_system):
        self.rag = rag_system
        self.client = Anthropic()

    def run(self, question: str) -> str:
        # Decide if RAG is needed
        if self._needs_retrieval(question):
            context = self.rag.retrieve(question)
            return self._generate_with_context(question, context)
        else:
            return self._generate_direct(question)

    def _needs_retrieval(self, question: str) -> bool:
        """Determine if question needs external knowledge."""
        response = self.client.messages.create(
            model="claude-sonnet-4-20250514",
            max_tokens=10,
            messages=[{
                "role": "user",
                "content": f"Does this question require specific document lookup? '{question}' Reply YES or NO."
            }]
        )
        return "YES" in response.content[0].text.upper()

    def _generate_with_context(self, question: str, context: list[str]) -> str:
        context_text = "\n\n".join(f"[{i+1}] {c}" for i, c in enumerate(context))
        response = self.client.messages.create(
            model="claude-sonnet-4-20250514",
            max_tokens=2048,
            messages=[{
                "role": "user",
                "content": f"""Use these sources to answer:

{context_text}

Question: {question}

Cite sources using [1], [2], etc."""
            }]
        )
        return response.content[0].text
```

---

## Evaluation

```python
def evaluate_rag(rag_system, test_cases: list[dict]) -> dict:
    """Evaluate RAG performance."""
    results = {
        "retrieval_precision": [],
        "retrieval_recall": [],
        "answer_relevance": [],
        "faithfulness": []
    }

    for case in test_cases:
        question = case["question"]
        expected_docs = case["relevant_docs"]
        expected_answer = case["answer"]

        # Evaluate retrieval
        retrieved = rag_system.retrieve(question)
        precision = len(set(retrieved) & set(expected_docs)) / len(retrieved)
        recall = len(set(retrieved) & set(expected_docs)) / len(expected_docs)

        results["retrieval_precision"].append(precision)
        results["retrieval_recall"].append(recall)

        # Evaluate generation
        answer = rag_system.query(question)
        relevance = score_relevance(answer, expected_answer)
        faithfulness = score_faithfulness(answer, retrieved)

        results["answer_relevance"].append(relevance)
        results["faithfulness"].append(faithfulness)

    return {k: sum(v) / len(v) for k, v in results.items()}
```
