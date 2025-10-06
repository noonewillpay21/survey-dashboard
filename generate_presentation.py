
import os
import glob
import re
import json
import uuid
import datetime
import argparse
import random
from pptx import Presentation
from pptx.util import Pt

# --- CONFIGURATION ---
AUTHOR_NAME = "No One Will Pay Book Club"
PRESENTER_CONTACT = "Contact: @NooneWillPay"
FONT_FAMILY = "Futura"

# --- HELPER FUNCTIONS ---

def parse_workbooks(input_dir):
    """Parses all markdown workbooks, extracting structured content."""
    print(f"Parsing workbooks from: {input_dir}")
    parsed_chapters = []
    for md_file in sorted(glob.glob(os.path.join(input_dir, "*.md"))):
        with open(md_file, 'r', encoding='utf-8') as f:
            content = f.read()
            base_name = os.path.basename(md_file).replace('.md', '').replace('_', ' ')
            base_name = re.sub(r"^\d+\s+", "", base_name)
            chapter_title_match = re.search(r"^(?:#|##)\s+(.*)", content, re.MULTILINE)
            chapter_title = chapter_title_match.group(1).strip() if chapter_title_match else base_name
            summary = ' '.join(re.findall(r"### Summary\n(.*?)(?:\n###|$)", content, re.DOTALL)).strip()
            topics = [t.strip() for t in re.findall(r"- (.*)", ' '.join(re.findall(r"### Topics\n(.*?)(?:\n###|$)", content, re.DOTALL)))]
            insights = [i.strip() for i in re.findall(r"- (.*)", ' '.join(re.findall(r"### Insights\n(.*?)(?:\n###|$)", content, re.DOTALL)))]
            parsed_chapters.append({
                "id": base_name, "title": chapter_title, "summary": summary,
                "topics": topics, "insights": insights
            })
    print(f"Found and parsed {len(parsed_chapters)} chapters.")
    return parsed_chapters

def generate_discussion_prompt(topic):
    """Generates a relevant discussion prompt for a given topic."""
    prompts = [
        f"How does the concept of '{topic}' challenge your perspective?",
        f"What are the real-world implications of '{topic}' today?",
        f"Do you agree or disagree with the author\'s take on '{topic}'? Why?",
        f"How could we apply the lessons about '{topic}' in our own lives?"
    ]
    return random.choice(prompts)

def generate_image_prompt(slide_title, slide_body):
    """Creates a more artistic and allegorical image prompt."""
    body_words = slide_body.split()
    if len(body_words) < 2:
        # If body is empty or has one word, use the title for keywords
        keywords = f"{slide_title.replace(':', '')}"
    else:
        # Otherwise, use the title and random words from the body
        keywords = f"{slide_title.split(':')[-1].strip()},{random.choice(body_words)},{random.choice(body_words)}"

    styles = [
        "An allegorical oil painting, style of the old masters, dramatic lighting.",
        "A piece of futuristic digital art, blending organic and geometric shapes, neon accents.",
        "A minimalist and symbolic ink wash painting, Japanese sumi-e style.",
        "A cinematic, wide-angle shot of a vast landscape representing the concept, epic and awe-inspiring.",
        "An abstract sculpture made of impossible materials, representing the tension in the idea."
    ]
    return f"{random.choice(styles)} Theme: {keywords}. Color Palette: Deep blues, purples, and shimmering golds."

def create_presentation_for_workbook(workbook, output_path):
    """Generates a high-quality, 21-slide presentation for a single workbook."""
    print(f"\n--- Generating high-quality presentation for: {workbook['title']} ---")
    prs = Presentation()
    slides_data = []

    # --- 1. SYNTHESIZE AND STRUCTURE CONTENT ---
    key_questions = [f"- {generate_discussion_prompt(topic)}" for topic in workbook['topics'][:3]]
    core_thesis = (workbook['summary'].split('.')[0] + '.') if '.' in workbook['summary'] else workbook['summary']
    
    content_pool = []
    for topic in workbook['topics']:
        body = f"The chapter delves into the principle of {topic}, exploring its historical context and modern-day relevance. It serves as a cornerstone for the author\'s main arguments."
        body += f"\n\nDiscussion Prompt:\n{generate_discussion_prompt(topic)}"
        content_pool.append({"title": f"Key Theme: {topic}", "body": body})

    for insight in workbook['insights']:
        body = f"A pivotal insight from the chapter is: \"{insight}\". This idea challenges conventional thinking and invites us to reconsider our assumptions."
        body += f"\n\nDiscussion Prompt:\nHow does this insight connect to your own experiences?"
        content_pool.append({"title": "A Critical Insight", "body": body})

    # --- 2. BUILD THE 21-SLIDE NARRATIVE ---
    # Section 1: Setting the Stage (3 slides)
    slides_data.append({"title": workbook['title'], "body": f"A Book Club Analysis\nBy {AUTHOR_NAME}\n{datetime.date.today().strftime('%B %d, %Y')}"})
    slides_data.append({"title": "The Author's Core Thesis", "body": core_thesis})
    slides_data.append({"title": "Key Questions for Our Discussion", "body": '\n'.join(key_questions)})

    # Section 2: Deconstructing the Arguments (12 slides)
    for i in range(12):
        if i < len(content_pool):
            slides_data.append(content_pool[i])
        else:
            slides_data.append({"title": "Additional Analysis", "body": "This space can be used for further notes or discussion points from the group."})

    # Section 3: Critical Analysis & Connections (3 slides)
    slides_data.append({"title": "A Point of Contention", "body": f"Consider the most challenging idea in this chapter. For many, it is: \"{random.choice(workbook['insights']) if workbook['insights'] else 'the central thesis'}\".\n\nDiscussion Prompt:\nDoes this idea hold up to scrutiny? What are its strongest and weakest points?"})
    slides_data.append({"title": "Relevance in the Modern World", "body": "How do the ideas from this chapter connect to current events, technological trends, or our social landscape?\n\nThis is an open floor for the group to draw parallels between the text and today's world."})
    slides_data.append({"title": "What Might the Author Be Missing?", "body": "No single work can cover all perspectives. What counter-arguments, alternative theories, or different viewpoints could enrich our understanding of this chapter\'s topic?\n\nThis is a prompt to think critically beyond the text."})

    # Section 4: Conclusion (3 slides)
    slides_data.append({"title": "Chapter in a Nutshell", "body": workbook['summary']})
    slides_data.append({"title": "Key Takeaways", "body": '\n'.join([f"- {i}" for i in workbook['insights'][:5]])})
    slides_data.append({"title": "Thank You & Continue the Conversation", "body": f"Further thoughts and discussions are welcome.\n\n{PRESENTER_CONTACT}"})

    # --- 3. GENERATE THE PPTX FILE ---
    for data in slides_data:
        slide_layout = prs.slide_layouts[5] # Blank slide layout
        slide = prs.slides.add_slide(slide_layout)
        title_box = slide.shapes.add_textbox(Pt(30), Pt(20), Pt(860), Pt(100))
        body_box = slide.shapes.add_textbox(Pt(30), Pt(120), Pt(860), Pt(400))
        
        title_frame = title_box.text_frame
        title_frame.text = data['title']
        title_frame.paragraphs[0].font.bold = True
        title_frame.paragraphs[0].font.size = Pt(32)
        title_frame.paragraphs[0].font.name = FONT_FAMILY

        body_frame = body_box.text_frame
        body_frame.text = data['body']
        body_frame.paragraphs[0].font.size = Pt(18)
        body_frame.paragraphs[0].font.name = FONT_FAMILY

        slide.notes_slide.notes_text_frame.text = generate_image_prompt(data['title'], data['body'])

    sanitized_title = re.sub(r'[^\w\s-]', '', workbook['id']).strip().replace(' ', '_')
    output_filename = os.path.join(output_path, f"{sanitized_title}_Presentation_v2.pptx")
    prs.save(output_filename)
    print(f"Presentation saved to: {output_filename}")
    return output_filename, {"sections": ["Intro", "Arguments", "Critique", "Conclusion"]}

def write_log(output_file, section_structure, book_id):
    log_filename = os.path.splitext(output_file)[0] + ".json"
    with open(log_filename, 'w') as f:
        json.dump({
            "presentation_id": str(uuid.uuid4()), "book_id": book_id,
            "file_path": output_file, "section_structure": section_structure,
            "created_at": datetime.datetime.now(datetime.UTC).isoformat(), "version": 2
        }, f, indent=4)
    print(f"Metadata log saved to: {log_filename}")

def main():
    parser = argparse.ArgumentParser(description="Generate a unique, high-quality PowerPoint for each Markdown workbook.")
    parser.add_argument("--input-dir", default="/Users/nw/Noone.Will.Pay/Book Resources/Book Club Workbooks")
    parser.add_argument("--output-dir", default="/Users/nw/Noone.Will.Pay/Book Resources/Book Club Slides")
    args = parser.parse_args()

    if not os.path.isdir(args.input_dir): return print(f"Error: Input directory not found.")
    os.makedirs(args.output_dir, exist_ok=True)

    workbooks = parse_workbooks(args.input_dir)
    if not workbooks: return print("No workbooks found. Exiting.")

    for workbook in workbooks:
        output_file, section_structure = create_presentation_for_workbook(workbook, args.output_dir)
        write_log(output_file, section_structure, book_id=workbook['id'])
    
    print("\n\nAll high-quality presentations generated successfully.")

if __name__ == "__main__":
    main()
