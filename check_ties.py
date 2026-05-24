import csv
with open("assets/data/oscar_nominee.csv") as f:
    reader = csv.DictReader(f)
    for row in reader:
        if row["Ceremony"] == "98" and row["CanonicalCategory"] == "SHORT FILM (Live Action)":
            print(row["Film"])
