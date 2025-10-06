-- Schema for the Presentations table to store metadata about generated PowerPoint presentations.

CREATE TABLE Presentations (
    presentation_id UUID PRIMARY KEY,
    book_id UUID, -- Foreign key referencing a "Books" table (assuming it exists)
    file_path VARCHAR(255) NOT NULL, -- URL or path to the .pptx file in cloud storage
    section_structure JSON NOT NULL, -- JSON object describing the section and slide mapping
    created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP,
    version INTEGER NOT NULL,
    -- Optional: Foreign key constraint
    -- FOREIGN KEY (book_id) REFERENCES Books(book_id)
);

-- Indexes for efficient querying
CREATE INDEX idx_presentation_book_id ON Presentations(book_id);
CREATE INDEX idx_presentation_created_at ON Presentations(created_at);

COMMENT ON TABLE Presentations IS ''Stores metadata for generated PowerPoint presentations, linking them to books and storing their file location and structure.'';
COMMENT ON COLUMN Presentations.presentation_id IS ''Unique identifier for the presentation.'';
COMMENT ON COLUMN Presentations.book_id IS ''Identifier for the book this presentation is based on.'';
COMMENT ON COLUMN Presentations.file_path IS ''Path to the .pptx file (e.g., an S3 URL).'';
COMMENT ON COLUMN Presentations.section_structure IS ''JSON defining the thematic sections and slide distribution.'';
COMMENT ON COLUMN Presentations.created_at IS ''Timestamp of when the presentation was generated.'';
COMMENT ON COLUMN Presentations.version IS ''Version number, incremented on regeneration.'';
