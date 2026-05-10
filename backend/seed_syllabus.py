import firebase_admin
from firebase_admin import credentials, firestore

cred = credentials.Certificate("serviceAccountKey.json")
try:
    firebase_admin.initialize_app(cred)
except ValueError:
    pass

db = firestore.client()

# SIÊU KHO DỮ LIỆU - ĐÃ BỔ SUNG CÂU VÍ DỤ CHO TOÀN BỘ 300 TỪ VỰNG
TOPICS_DATA = {
    "family_relations": {
        "title": "Gia đình & Mối quan hệ",
        "description": "Từ vựng về tình cảm, gia đình và huyết thống",
        "image_url": "https://images.unsplash.com/photo-1620288627223-53302f4e8c74?q=80&w=800&auto=format&fit=crop",
        "levels": {
            "A1": [
                ("mother", "/ˈmʌð.ər/", "mẹ", "My mother cooks dinner every evening."), 
                ("father", "/ˈfɑː.ðər/", "bố", "His father is an engineer."), 
                ("brother", "/ˈbrʌð.ər/", "anh/em trai", "I play soccer with my brother."), 
                ("sister", "/ˈsɪs.tər/", "chị/em gái", "She looks exactly like her sister."), 
                ("friend", "/frend/", "bạn bè", "He is my best friend.")
            ],
            "A2": [
                ("relative", "/ˈrel.ə.tɪv/", "họ hàng", "Many relatives came to the party."), 
                ("nephew", "/ˈnef.juː/", "cháu trai", "My nephew is 5 years old."), 
                ("niece", "/niːs/", "cháu gái", "Her niece loves drawing."), 
                ("wedding", "/ˈwed.ɪŋ/", "đám cưới", "They invited me to their wedding."), 
                ("guest", "/ɡest/", "khách mời", "We have special guests today.")
            ],
            "B1": [
                ("sibling", "/ˈsɪb.lɪŋ/", "anh chị em ruột", "Do you have any siblings?"), 
                ("childhood", "/ˈtʃaɪld.hʊd/", "tuổi thơ", "I had a very happy childhood."), 
                ("divorce", "/dɪˈvɔːs/", "ly hôn", "They decided to get a divorce after ten years."), 
                ("argue", "/ˈɑːɡ.juː/", "cãi vã", "Kids often argue with their parents."), 
                ("forgive", "/fəˈɡɪv/", "tha thứ", "I will never forgive him for lying.")
            ],
            "B2": [
                ("upbringing", "/ˈʌpˌbrɪŋ.ɪŋ/", "sự nuôi dưỡng", "She had a strict upbringing."), 
                ("offspring", "/ˈɒf.sprɪŋ/", "con cái", "The bird protects its offspring from predators."), 
                ("acquaintance", "/əˈkweɪn.təns/", "người quen", "He is just a business acquaintance."), 
                ("resemble", "/rɪˈzem.bəl/", "giống nhau", "You closely resemble your grandmother."), 
                ("nurture", "/ˈnɜː.tʃər/", "nuôi nấng", "Parents must nurture their children's talents.")
            ],
            "C1": [
                ("kinship", "/ˈkɪn.ʃɪp/", "tình máu mủ", "They felt a strong sense of kinship."), 
                ("descendant", "/dɪˈsen.dənt/", "hậu duệ", "He is a direct descendant of the king."), 
                ("alienate", "/ˈeɪ.li.ə.neɪt/", "xa lánh", "His behavior will only alienate his friends."), 
                ("estrangement", "/ɪˈstreɪndʒ.mənt/", "sự ghẻ lạnh", "The argument led to a long estrangement between the brothers."), 
                ("inseparable", "/ɪnˈsep.ər.ə.bəl/", "không thể tách rời", "Since childhood, the two girls have been inseparable.")
            ],
            "C2": [
                ("consanguinity", "/ˌkɒn.sæŋˈɡwɪn.ə.ti/", "quan hệ huyết thống", "Marriage within close degrees of consanguinity is illegal."), 
                ("progenitor", "/prəʊˈdʒen.ɪ.tər/", "tổ tiên", "He is considered the progenitor of modern art."), 
                ("fraternal", "/frəˈtɜː.nəl/", "thuộc về anh em", "They share a strong fraternal bond."), 
                ("uxorious", "/ʌkˈsɔː.ri.əs/", "sợ vợ/yêu vợ thái quá", "The uxorious husband agreed to all her demands."), 
                ("filial", "/ˈfɪl.i.əl/", "đạo hiếu", "He always treats his parents with filial respect.")
            ]
        }
    },
    "work_business": {
        "title": "Công việc & Kinh doanh",
        "description": "Từ vựng chốn công sở, thương mại và khởi nghiệp",
        "image_url": "https://images.unsplash.com/photo-1618044733300-9472054094ee?q=80&w=800&auto=format&fit=crop",
        "levels": {
            "A1": [
                ("job", "/dʒɒb/", "công việc", "I have a new job at the bank."), 
                ("boss", "/bɒs/", "sếp", "My boss is very friendly."), 
                ("office", "/ˈɒf.ɪs/", "văn phòng", "She works in a big office."), 
                ("money", "/ˈmʌn.i/", "tiền bạc", "We need money to buy food."), 
                ("worker", "/ˈwɜː.kər/", "công nhân", "The factory hired many new workers.")
            ],
            "A2": [
                ("salary", "/ˈsæl.ər.i/", "tiền lương", "He earns a high salary."), 
                ("colleague", "/ˈkɒl.iːɡ/", "đồng nghiệp", "I went to lunch with a colleague."), 
                ("manager", "/ˈmæn.ɪ.dʒər/", "quản lý", "The manager organized a team meeting."), 
                ("meeting", "/ˈmiː.tɪŋ/", "cuộc họp", "We have a meeting at 2 PM."), 
                ("client", "/ˈklaɪ.ənt/", "khách hàng", "The client was happy with our service.")
            ],
            "B1": [
                ("promotion", "/prəˈməʊ.ʃən/", "sự thăng chức", "She worked hard to get a promotion."), 
                ("interview", "/ˈɪn.tə.vjuː/", "phỏng vấn", "I am preparing for a job interview tomorrow."), 
                ("contract", "/ˈkɒn.trækt/", "hợp đồng", "Please sign the contract before Friday."), 
                ("profit", "/ˈprɒf.ɪt/", "lợi nhuận", "The company made a huge profit this year."), 
                ("industry", "/ˈɪn.də.stri/", "ngành công nghiệp", "The tech industry is growing rapidly.")
            ],
            "B2": [
                ("entrepreneur", "/ˌɒn.trə.prəˈnɜːr/", "doanh nhân", "The successful entrepreneur shared his story."), 
                ("corporate", "/ˈkɔː.pər.ət/", "thuộc đoàn thể", "She enjoys the corporate culture here."), 
                ("revenue", "/ˈrev.ən.juː/", "doanh thu", "The new product boosted our total revenue."), 
                ("negotiate", "/nəˈɡəʊ.ʃi.eɪt/", "đàm phán", "We need to negotiate a better deal."), 
                ("bankruptcy", "/ˈbæŋ.krəpt.si/", "phá sản", "The small business is facing bankruptcy.")
            ],
            "C1": [
                ("lucrative", "/ˈluː.krə.tɪv/", "sinh lời nhiều", "He gave up a lucrative career in law."), 
                ("acquisition", "/ˌæk.wɪˈzɪʃ.ən/", "sự mua lại/sát nhập", "The acquisition of the rival firm was successful."), 
                ("stakeholder", "/ˈsteɪkˌhəʊl.dər/", "bên có quyền lợi liên quan", "All stakeholders must agree on the new policy."), 
                ("delegate", "/ˈdel.ɪ.ɡət/", "ủy quyền", "A good leader knows how to delegate tasks."), 
                ("monopoly", "/məˈnɒp.əl.i/", "sự độc quyền", "The government aims to break the company's monopoly.")
            ],
            "C2": [
                ("remuneration", "/rɪˌmjuː.nəˈreɪ.ʃən/", "thù lao", "They demanded adequate remuneration for their work."), 
                ("conglomerate", "/kənˈɡlɒm.ər.ət/", "tập đoàn đa ngành", "The media conglomerate owns several TV stations."), 
                ("nepotism", "/ˈnep.ə.tɪ.zəm/", "tình trạng con ông cháu cha", "He was accused of nepotism when he hired his nephew."), 
                ("synergy", "/ˈsɪn.ə.dʒi/", "tác dụng hợp lực", "The merger created valuable synergy between the teams."), 
                ("laissez-faire", "/ˌles.eɪˈfeər/", "chính sách tự do kinh doanh", "A laissez-faire economic policy encourages free trade.")
            ]
        }
    },
    "education_learning": {
        "title": "Giáo dục & Học thuật",
        "description": "Sẵn sàng cho IELTS và môi trường học thuật",
        "image_url": "https://images.unsplash.com/photo-1620641788421-7a1c342ea42e?q=80&w=800&auto=format&fit=crop",
        "levels": {
            "A1": [
                ("school", "/skuːl/", "trường học", "I go to school by bus."), 
                ("book", "/bʊk/", "quyển sách", "She is reading an interesting book."), 
                ("pen", "/pen/", "cây bút", "Can I borrow your blue pen?"), 
                ("student", "/ˈstjuː.dənt/", "học sinh", "He is a good student."), 
                ("read", "/riːd/", "đọc", "I love to read before bed.")
            ],
            "A2": [
                ("lesson", "/ˈles.ən/", "bài học", "The English lesson starts at 8 AM."), 
                ("exam", "/ɪɡˈzæm/", "kỳ thi", "I passed the final exam."), 
                ("homework", "/ˈhəʊm.wɜːk/", "bài tập về nhà", "Have you finished your math homework?"), 
                ("library", "/ˈlaɪ.brər.i/", "thư viện", "We studied together in the library."), 
                ("subject", "/ˈsʌb.dʒekt/", "môn học", "Science is my favorite subject.")
            ],
            "B1": [
                ("degree", "/dɪˈɡriː/", "bằng cấp", "She holds a master's degree in biology."), 
                ("graduate", "/ˈɡrædʒ.u.ət/", "tốt nghiệp", "He will graduate from university next year."), 
                ("assignment", "/əˈsaɪn.mənt/", "bài tập lớn", "The history assignment is due on Monday."), 
                ("lecture", "/ˈlek.tʃər/", "bài giảng", "The professor delivered a fascinating lecture."), 
                ("scholarship", "/ˈskɒl.ə.ʃɪp/", "học bổng", "He won a scholarship to study abroad.")
            ],
            "B2": [
                ("curriculum", "/kəˈrɪk.jə.ləm/", "chương trình giảng dạy", "Coding has been added to the school curriculum."), 
                ("plagiarism", "/ˈpleɪ.dʒər.ɪ.zəm/", "đạo văn", "Plagiarism is strictly forbidden here."), 
                ("tuition", "/tʃuːˈɪʃ.ən/", "học phí", "University tuition fees have increased again."), 
                ("illiterate", "/ɪˈlɪt.ər.ət/", "mù chữ", "Many children in the region are still illiterate."), 
                ("cognition", "/kɒɡˈnɪʃ.ən/", "nhận thức", "Reading helps improve human cognition.")
            ],
            "C1": [
                ("pedagogy", "/ˈped.ə.ɡɒdʒ.i/", "sư phạm", "Her approach to pedagogy is highly innovative."), 
                ("didactic", "/daɪˈdæk.tɪk/", "mang tính giáo huấn", "The novel has a strongly didactic tone."), 
                ("erudite", "/ˈer.ʊ.daɪt/", "uyên bác", "The professor gave an erudite presentation."), 
                ("epistemology", "/ɪˌpɪs.təˈmɒl.ə.dʒi/", "nhận thức luận", "He specializes in the epistemology of science."), 
                ("empirical", "/ɪmˈpɪr.ɪ.kəl/", "dựa trên kinh nghiệm", "We need empirical evidence to support this theory.")
            ],
            "C2": [
                ("omniscience", "/ɒmˈnɪs.i.əns/", "sự thông suốt vạn vật", "No human being can claim absolute omniscience."), 
                ("pedantic", "/pəˈdæn.tɪk/", "thái quá về tiểu tiết học thuật", "His pedantic teaching style bored the students."), 
                ("heuristic", "/hjʊəˈrɪs.tɪk/", "phương pháp tự tìm tòi", "The school adopts a heuristic approach to learning."), 
                ("autodidact", "/ˌɔː.təʊˈdaɪ.dækt/", "người tự học", "Being an autodidact, he learned to code by himself."), 
                ("obfuscate", "/ˈɒb.fʌs.keɪt/", "làm mờ mịt, khó hiểu", "The writer deliberately obfuscates the main issue.")
            ]
        }
    },
    "health_medicine": {
        "title": "Sức khỏe & Y tế",
        "description": "Bệnh tật, thuốc men và lối sống lành mạnh",
        "image_url": "https://images.unsplash.com/photo-1631556097152-c3132bfbc0bd?q=80&w=800&auto=format&fit=crop",
        "levels": {
            "A1": [
                ("sick", "/sɪk/", "ốm", "I feel sick today."), 
                ("doctor", "/ˈdɒk.tər/", "bác sĩ", "You should see a doctor."), 
                ("hospital", "/ˈhɒs.pɪ.təl/", "bệnh viện", "The hospital is near my house."), 
                ("head", "/hed/", "đầu", "I bumped my head on the door."), 
                ("pain", "/peɪn/", "đau đớn", "He felt a sharp pain in his leg.")
            ],
            "A2": [
                ("medicine", "/ˈmed.ɪ.sən/", "thuốc", "Did you take your medicine?"), 
                ("nurse", "/nɜːs/", "y tá", "The nurse checked my temperature."), 
                ("healthy", "/ˈhel.θi/", "khỏe mạnh", "Eating vegetables keeps you healthy."), 
                ("dentist", "/ˈden.tɪst/", "nha sĩ", "I go to the dentist twice a year."), 
                ("blood", "/blʌd/", "máu", "There was blood on his shirt.")
            ],
            "B1": [
                ("disease", "/dɪˈziːz/", "căn bệnh", "Heart disease is very common here."), 
                ("surgery", "/ˈsɜː.dʒər.i/", "phẫu thuật", "She needs surgery on her knee."), 
                ("symptom", "/ˈsɪmp.təm/", "triệu chứng", "Fever is a common symptom of the flu."), 
                ("pharmacy", "/ˈfɑː.mə.si/", "hiệu thuốc", "I bought aspirin at the pharmacy."), 
                ("recover", "/rɪˈkʌv.ər/", "hồi phục", "It took him weeks to recover from the illness.")
            ],
            "B2": [
                ("immune", "/ɪˈmjuːn/", "miễn dịch", "Vaccines help build your immune system."), 
                ("chronic", "/ˈkrɒn.ɪk/", "mãn tính", "He suffers from chronic back pain."), 
                ("prescription", "/prɪˈskrɪp.ʃən/", "đơn thuốc", "You need a prescription for these pills."), 
                ("vaccine", "/ˈvæk.siːn/", "vắc-xin", "Researchers developed a new COVID-19 vaccine."), 
                ("diagnosis", "/ˌdaɪ.əɡˈnəʊ.sɪs/", "sự chẩn đoán", "The early diagnosis saved her life.")
            ],
            "C1": [
                ("epidemic", "/ˌep.ɪˈdem.ɪk/", "dịch bệnh", "The flu epidemic spread quickly across the country."), 
                ("prognosis", "/prɒɡˈnəʊ.sɪs/", "tiên lượng bệnh", "The doctor gave a positive prognosis for her recovery."), 
                ("sedentary", "/ˈsed.ən.tər.i/", "ít vận động", "A sedentary lifestyle can lead to obesity."), 
                ("metabolism", "/məˈtæb.əl.ɪ.zəm/", "sự trao đổi chất", "Exercise helps to speed up your metabolism."), 
                ("placebo", "/pləˈsiː.bəʊ/", "thuốc giả dược", "Half the patients were given a placebo.")
            ],
            "C2": [
                ("pathology", "/pəˈθɒl.ə.dʒi/", "bệnh lý học", "She is studying plant pathology."), 
                ("carcinogenic", "/ˌkɑː.sɪ.nəˈdʒen.ɪk/", "gây ung thư", "Cigarette smoke contains carcinogenic substances."), 
                ("euthanasia", "/ˌjuː.θəˈneɪ.zi.ə/", "trợ tử", "The debate over legalizing euthanasia continues."), 
                ("hypochondriac", "/ˌhaɪ.pəˈkɒn.dri.æk/", "chứng hoang tưởng bệnh tật", "My uncle is a hypochondriac who visits the clinic weekly."), 
                ("palliative", "/ˈpæl.i.ə.tɪv/", "giảm nhẹ (triệu chứng)", "The clinic provides palliative care for terminally ill patients.")
            ]
        }
    },
    "tech_science": {
        "title": "Công nghệ & Khoa học",
        "description": "IT, Vũ trụ, AI và các phát minh tương lai",
        "image_url": "https://images.unsplash.com/photo-1614729939124-032f0b56c9ce?q=80&w=800&auto=format&fit=crop",
        "levels": {
            "A1": [
                ("computer", "/kəmˈpjuː.tər/", "máy tính", "I use a computer to do my homework."), 
                ("phone", "/fəʊn/", "điện thoại", "She is talking on the phone."), 
                ("screen", "/skriːn/", "màn hình", "The TV screen is very large."), 
                ("mouse", "/maʊs/", "con chuột", "Click the left button on the mouse."), 
                ("internet", "/ˈɪn.tə.net/", "mạng", "I read the news on the internet.")
            ],
            "A2": [
                ("software", "/ˈsɒft.weər/", "phần mềm", "You need to update the software."), 
                ("hardware", "/ˈhɑːd.weər/", "phần cứng", "The company sells computer hardware."), 
                ("password", "/ˈpɑːs.wɜːd/", "mật khẩu", "Never share your password with anyone."), 
                ("keyboard", "/ˈkiː.bɔːd/", "bàn phím", "Some letters on my keyboard are broken."), 
                ("download", "/ˌdaʊnˈləʊd/", "tải xuống", "You can download the app for free.")
            ],
            "B1": [
                ("database", "/ˈdeɪ.tə.beɪs/", "cơ sở dữ liệu", "All customer info is stored in the database."), 
                ("network", "/ˈnet.wɜːk/", "mạng lưới", "Our school has a secure wireless network."), 
                ("browser", "/ˈbraʊ.zər/", "trình duyệt", "Which web browser do you use?"), 
                ("innovation", "/ˌɪn.əˈveɪ.ʃən/", "sự đổi mới", "Technological innovation has changed our lives."), 
                ("device", "/dɪˈvaɪs/", "thiết bị", "This device tracks your heart rate.")
            ],
            "B2": [
                ("algorithm", "/ˈæl.ɡə.rɪ.ðəm/", "thuật toán", "The search engine uses a complex algorithm."), 
                ("encryption", "/ɪnˈkrɪp.ʃən/", "mã hóa", "Data encryption protects your privacy."), 
                ("artificial", "/ˌɑː.tɪˈfɪʃ.əl/", "nhân tạo", "Artificial intelligence is advancing rapidly."), 
                ("virtual", "/ˈvɜː.tʃu.əl/", "ảo", "They held a virtual meeting online."), 
                ("orbit", "/ˈɔː.bɪt/", "quỹ đạo", "The satellite was launched into Earth's orbit.")
            ],
            "C1": [
                ("quantum", "/ˈkwɒn.təm/", "lượng tử", "Quantum mechanics is a difficult subject."), 
                ("nanotechnology", "/ˌnæn.əʊ.tekˈnɒl.ə.dʒi/", "công nghệ nano", "Nanotechnology could revolutionize medicine."), 
                ("telemetry", "/təˈlem.ə.tri/", "đo lường từ xa", "The rocket sent telemetry data back to base."), 
                ("cybernetics", "/ˌsaɪ.bəˈnet.ɪks/", "điều khiển học", "He wrote a paper on the history of cybernetics."), 
                ("automation", "/ˌɔː.təˈmeɪ.ʃən/", "tự động hóa", "Automation will replace many manual jobs.")
            ],
            "C2": [
                ("singularity", "/ˌsɪŋ.ɡjəˈlær.ə.ti/", "điểm kỳ dị công nghệ", "Some fear the technological singularity is near."), 
                ("obsolescence", "/ˌɒb.səˈles.əns/", "sự lỗi thời", "Planned obsolescence forces consumers to buy new phones."), 
                ("ubiquitous", "/juːˈbɪk.wɪ.təs/", "có mặt khắp nơi", "Smartphones have become ubiquitous in modern society."), 
                ("paradigm", "/ˈpær.ə.daɪm/", "mô hình/hệ điều kiện", "The discovery caused a paradigm shift in physics."), 
                ("heuristic", "/hjʊəˈrɪs.tɪk/", "khám phá", "Antivirus software uses heuristic analysis to find new threats.")
            ]
        }
    },
    "travel_tourism": {
        "title": "Du lịch & Khám phá",
        "description": "Hành lý, hải quan, và những chuyến đi",
        "image_url": "https://images.unsplash.com/photo-1601662528567-526cd06f6582?q=80&w=800&auto=format&fit=crop",
        "levels": {
            "A1": [
                ("car", "/kɑːr/", "xe hơi", "We drove a red car to the park."), 
                ("bus", "/bʌs/", "xe buýt", "I take the bus to school."), 
                ("fly", "/flaɪ/", "bay", "Birds can fly in the sky."), 
                ("ticket", "/ˈtɪk.ɪt/", "vé", "I bought a ticket for the train."), 
                ("map", "/mæp/", "bản đồ", "Can you show me the way on the map?")
            ],
            "A2": [
                ("airport", "/ˈeə.pɔːt/", "sân bay", "We arrived at the airport two hours early."), 
                ("hotel", "/həʊˈtel/", "khách sạn", "We stayed in a nice hotel by the beach."), 
                ("luggage", "/ˈlʌɡ.ɪdʒ/", "hành lý", "Please put your luggage in the trunk."), 
                ("passport", "/ˈpɑːs.pɔːt/", "hộ chiếu", "You need a passport to travel abroad."), 
                ("tourist", "/ˈtʊə.rɪst/", "du khách", "The museum is full of foreign tourists.")
            ],
            "B1": [
                ("destination", "/ˌdes.tɪˈneɪ.ʃən/", "điểm đến", "Paris is a popular holiday destination."), 
                ("flight", "/flaɪt/", "chuyến bay", "Our flight was delayed by bad weather."), 
                ("passenger", "/ˈpæs.ən.dʒər/", "hành khách", "The bus can carry up to 50 passengers."), 
                ("customs", "/ˈkʌs.təmz/", "hải quan", "It took an hour to get through customs."), 
                ("souvenir", "/ˌsuː.vənˈɪər/", "quà lưu niệm", "I bought a mug as a souvenir from Rome.")
            ],
            "B2": [
                ("itinerary", "/aɪˈtɪn.ər.ər.i/", "lịch trình", "We planned a detailed itinerary for our trip."), 
                ("accommodation", "/əˌkɒm.əˈdeɪ.ʃən/", "chỗ ở", "The price includes flights and accommodation."), 
                ("expedition", "/ˌek.spəˈdɪʃ.ən/", "cuộc thám hiểm", "The scientific expedition reached the South Pole."), 
                ("layover", "/ˈleɪˌəʊ.vər/", "thời gian quá cảnh", "We had a three-hour layover in Dubai."), 
                ("picturesque", "/ˌpɪk.tʃərˈesk/", "đẹp như tranh", "We visited a picturesque village in the mountains.")
            ],
            "C1": [
                ("nomadic", "/nəʊˈmæd.ɪk/", "du mục", "The tribe lived a nomadic lifestyle in the desert."), 
                ("excursion", "/ɪkˈskɜː.ʃən/", "chuyến dã ngoại", "We went on a brief excursion to the coast."), 
                ("idiosyncrasy", "/ˌɪd.i.əˈsɪŋ.krə.si/", "đặc tính riêng (văn hóa)", "Bowing is a cultural idiosyncrasy in Japan."), 
                ("provincial", "/prəˈvɪn.ʃəl/", "thuộc về tỉnh lẻ", "He enjoys the quiet provincial life."), 
                ("cosmopolitan", "/ˌkɒz.məˈpɒl.ɪ.tən/", "mang tính quốc tế", "New York is a highly cosmopolitan city.")
            ],
            "C2": [
                ("itinerant", "/aɪˈtɪn.ər.ənt/", "nay đây mai đó", "The itinerant musician traveled from town to town."), 
                ("peregrination", "/ˌper.ə.ɡrɪˈneɪ.ʃən/", "chuyến vân du", "His long peregrination finally brought him home."), 
                ("parochial", "/pəˈrəʊ.ki.əl/", "thiển cận/địa phương chủ nghĩa", "They have a very parochial view of global politics."), 
                ("vagabond", "/ˈvæɡ.ə.bɒnd/", "kẻ lang thang", "The old vagabond wandered the streets."), 
                ("ubiquity", "/juːˈbɪk.wɪ.ti/", "sự có mặt khắp nơi", "The ubiquity of fast food chains is alarming.")
            ]
        }
    },
    "food_dining": {
        "title": "Ẩm thực & Ăn uống",
        "description": "Nguyên liệu, cách nấu nướng và nhà hàng",
        "image_url": "https://images.unsplash.com/photo-1625631980783-169f4492bfd3?q=80&w=800&auto=format&fit=crop",
        "levels": {
            "A1": [
                ("water", "/ˈwɔː.tər/", "nước", "I need to drink some water."), 
                ("food", "/fuːd/", "thức ăn", "This food is very tasty."), 
                ("eat", "/iːt/", "ăn", "What do you want to eat?"), 
                ("drink", "/drɪŋk/", "uống", "She likes to drink tea."), 
                ("apple", "/ˈæp.əl/", "quả táo", "He ate a red apple.")
            ],
            "A2": [
                ("restaurant", "/ˈres.trɒnt/", "nhà hàng", "Let's go to a restaurant for dinner."), 
                ("menu", "/ˈmen.juː/", "thực đơn", "Can I see the menu, please?"), 
                ("breakfast", "/ˈbrek.fəst/", "bữa sáng", "I had eggs for breakfast."), 
                ("dinner", "/ˈdɪn.ər/", "bữa tối", "Dinner is ready!"), 
                ("sweet", "/swiːt/", "ngọt", "This cake is too sweet.")
            ],
            "B1": [
                ("recipe", "/ˈres.ɪ.pi/", "công thức nấu ăn", "I found a great recipe for chocolate cookies."), 
                ("ingredient", "/ɪnˈɡriː.di.ənt/", "nguyên liệu", "Do we have all the ingredients for the soup?"), 
                ("delicious", "/dɪˈlɪʃ.əs/", "ngon miệng", "The meal you cooked was delicious."), 
                ("vegetarian", "/ˌvedʒ.ɪˈteə.ri.ən/", "người ăn chay", "The restaurant offers many vegetarian options."), 
                ("dessert", "/dɪˈzɜːt/", "món tráng miệng", "We had ice cream for dessert.")
            ],
            "B2": [
                ("cuisine", "/kwɪˈziːn/", "ẩm thực", "Italian cuisine is famous worldwide."), 
                ("nutrition", "/njuːˈtrɪʃ.ən/", "dinh dưỡng", "Good nutrition is essential for growing children."), 
                ("culinary", "/ˈkʌl.ɪ.nər.i/", "thuộc về nấu nướng", "She possesses excellent culinary skills."), 
                ("appetite", "/ˈæp.ə.taɪt/", "sự thèm ăn", "The long walk gave me a huge appetite."), 
                ("beverage", "/ˈbev.ər.ɪdʒ/", "đồ uống", "What beverage would you like to order?")
            ],
            "C1": [
                ("gastronomy", "/ɡæsˈtrɒn.ə.mi/", "nghệ thuật sành ăn", "Molecular gastronomy blends physics with food."), 
                ("gluttony", "/ˈɡlʌt.ən.i/", "thói háu ăn", "He was criticized for his absolute gluttony."), 
                ("connoisseur", "/ˌkɒn.əˈsɜːr/", "người sành sỏi", "He is a wine connoisseur."), 
                ("succulent", "/ˈsʌk.jə.lənt/", "mọng nước", "The chef served a succulent piece of steak."), 
                ("palatable", "/ˈpæl.ə.tə.bəl/", "ngon miệng/dễ chấp nhận", "They tried to make the diet food more palatable.")
            ],
            "C2": [
                ("epicurean", "/ˌep.ɪ.kjʊəˈriː.ən/", "người theo chủ nghĩa hưởng thụ (ăn uống)", "They enjoyed an epicurean feast at the gala."), 
                ("satiate", "/ˈseɪ.ʃi.eɪt/", "thỏa mãn (cơn đói)", "Nothing could satiate his endless hunger."), 
                ("insatiable", "/ɪnˈseɪ.ʃə.bəl/", "không thể thỏa mãn", "He has an insatiable appetite for spicy food."), 
                ("cloying", "/ˈklɔɪ.ɪŋ/", "ngọt ngấy", "The dessert had a cloying sweetness."), 
                ("voracious", "/vəˈreɪ.ʃəs/", "ngấu nghiến", "The teenager is a voracious eater.")
            ]
        }
    },
    "environment_nature": {
        "title": "Môi trường & Thiên nhiên",
        "description": "Biến đổi khí hậu, động vật và trái đất",
        "image_url": "https://images.unsplash.com/photo-1618005182384-a83a8bd57fbe?q=80&w=800&auto=format&fit=crop",
        "levels": {
            "A1": [
                ("tree", "/triː/", "cái cây", "There is a big tree in the garden."), 
                ("water", "/ˈwɔː.tər/", "nước", "Fish live in the water."), 
                ("sun", "/sʌn/", "mặt trời", "The sun is shining brightly."), 
                ("animal", "/ˈæn.ɪ.məl/", "động vật", "The dog is a friendly animal."), 
                ("rain", "/reɪn/", "cơn mưa", "It will rain tomorrow.")
            ],
            "A2": [
                ("river", "/ˈrɪv.ər/", "dòng sông", "We went fishing in the river."), 
                ("forest", "/ˈfɒr.ɪst/", "khu rừng", "Many birds live in the forest."), 
                ("mountain", "/ˈmaʊn.tɪn/", "ngọn núi", "They climbed the high mountain."), 
                ("weather", "/ˈweð.ər/", "thời tiết", "The weather is very nice today."), 
                ("earth", "/ɜːθ/", "trái đất", "The moon goes around the earth.")
            ],
            "B1": [
                ("pollution", "/pəˈluː.ʃən/", "sự ô nhiễm", "Air pollution is a major problem in cities."), 
                ("climate", "/ˈklaɪ.mət/", "khí hậu", "The climate here is very dry."), 
                ("environment", "/ɪnˈvaɪ.rən.mənt/", "môi trường", "We must protect the natural environment."), 
                ("recycle", "/ˌriːˈsaɪ.kəl/", "tái chế", "Don't forget to recycle your plastic bottles."), 
                ("wildlife", "/ˈwaɪld.laɪf/", "động vật hoang dã", "The park is a safe haven for local wildlife.")
            ],
            "B2": [
                ("conservation", "/ˌkɒn.səˈveɪ.ʃən/", "sự bảo tồn", "Wildlife conservation requires global effort."), 
                ("ecosystem", "/ˈiː.kəʊˌsɪs.təm/", "hệ sinh thái", "Pollution can destroy the fragile marine ecosystem."), 
                ("extinct", "/ɪkˈstɪŋkt/", "tuyệt chủng", "Dinosaurs went extinct millions of years ago."), 
                ("habitat", "/ˈhæb.ɪ.tæt/", "môi trường sống", "The panda's natural habitat is shrinking."), 
                ("renewable", "/rɪˈnjuː.ə.bəl/", "có thể tái tạo", "Solar and wind are renewable energy sources.")
            ],
            "C1": [
                ("biodiversity", "/ˌbaɪ.əʊ.daɪˈvɜː.sə.ti/", "đa dạng sinh học", "The rainforest boasts incredible biodiversity."), 
                ("deforestation", "/diːˌfɒr.ɪˈsteɪ.ʃən/", "sự phá rừng", "Deforestation contributes to global warming."), 
                ("emission", "/ɪˈmɪʃ.ən/", "khí thải", "The government aims to reduce carbon emissions."), 
                ("catastrophe", "/kəˈtæs.trə.fi/", "thảm họa", "The oil spill was an environmental catastrophe."), 
                ("pristine", "/ˈprɪs.tiːn/", "nguyên sơ", "They camped by a pristine mountain lake.")
            ],
            "C2": [
                ("ubiquitous", "/juːˈbɪk.wɪ.təs/", "có mặt khắp nơi", "Plastic waste is now ubiquitous in our oceans."), 
                ("mitigation", "/ˌmɪt.ɪˈɡeɪ.ʃən/", "sự giảm nhẹ (thiên tai)", "We need strict policies for disaster mitigation."), 
                ("anthropogenic", "/ˌæn.θrə.pəˈdʒen.ɪk/", "do con người gây ra", "Climate change is largely an anthropogenic phenomenon."), 
                ("symbiosis", "/ˌsɪm.baɪˈəʊ.sɪs/", "sự cộng sinh", "Bees and flowers live in perfect symbiosis."), 
                ("cataclysm", "/ˈkæt.ə.klɪz.əm/", "đại hồng thủy/biến động lớn", "An ecological cataclysm wiped out the species.")
            ]
        }
    },
    "entertainment_media": {
        "title": "Giải trí & Truyền thông",
        "description": "Điện ảnh, âm nhạc, báo chí và mạng xã hội",
        "image_url": "https://images.unsplash.com/photo-1611162617474-5b21e879e113?q=80&w=800&auto=format&fit=crop",
        "levels": {
            "A1": [
                ("music", "/ˈmjuː.zɪk/", "âm nhạc", "I love listening to music."), 
                ("film", "/fɪlm/", "bộ phim", "We watched a funny film last night."), 
                ("game", "/ɡeɪm/", "trò chơi", "Let's play a video game."), 
                ("watch", "/wɒtʃ/", "xem", "I watch TV every evening."), 
                ("play", "/pleɪ/", "chơi", "The kids play in the yard.")
            ],
            "A2": [
                ("actor", "/ˈæk.tər/", "diễn viên nam", "He is a famous Hollywood actor."), 
                ("cinema", "/ˈsɪn.ə.mə/", "rạp chiếu phim", "Let's go to the cinema on Friday."), 
                ("news", "/njuːz/", "tin tức", "I read the news on my phone."), 
                ("concert", "/ˈkɒn.sət/", "buổi hòa nhạc", "The pop concert was amazing."), 
                ("ticket", "/ˈtɪk.ɪt/", "vé", "Did you buy the concert tickets?")
            ],
            "B1": [
                ("audience", "/ˈɔː.di.əns/", "khán giả", "The audience clapped loudly at the end."), 
                ("magazine", "/ˌmæɡ.əˈziːn/", "tạp chí", "She bought a fashion magazine."), 
                ("channel", "/ˈtʃæn.əl/", "kênh truyền hình", "Switch to the sports channel, please."), 
                ("celebrity", "/səˈleb.rə.ti/", "người nổi tiếng", "The magazine features interviews with celebrities."), 
                ("episode", "/ˈep.ɪ.səʊd/", "tập phim", "I can't wait to see the next episode.")
            ],
            "B2": [
                ("broadcast", "/ˈbrɔːd.kɑːst/", "phát sóng", "The match will be broadcast live tonight."), 
                ("journalist", "/ˈdʒɜː.nə.lɪst/", "nhà báo", "The journalist interviewed the prime minister."), 
                ("censorship", "/ˈsen.sə.ʃɪp/", "sự kiểm duyệt", "The film was banned due to strict censorship."), 
                ("exhibition", "/ˌek.sɪˈbɪʃ.ən/", "cuộc triển lãm", "The art exhibition opens next week."), 
                ("critique", "/krɪˈtiːk/", "bài phê bình", "The newspaper published a harsh critique of the movie.")
            ],
            "C1": [
                ("propaganda", "/ˌprɒp.əˈɡæn.də/", "sự tuyên truyền", "The poster was dismissed as political propaganda."), 
                ("paparazzi", "/ˌpæp.ərˈæt.si/", "thợ săn ảnh", "The actor was chased by the paparazzi."), 
                ("sensationalism", "/senˈseɪ.ʃən.əl.ɪ.zəm/", "xu hướng giật gân", "The tabloid relies on sensationalism to sell copies."), 
                ("ubiquitous", "/juːˈbɪk.wɪ.təs/", "nhan nhản khắp nơi", "Ads for that brand are ubiquitous on the internet."), 
                ("satire", "/ˈsæt.aɪər/", "sự châm biếm", "The show is a clever satire on modern politics.")
            ],
            "C2": [
                ("iconoclast", "/aɪˈkɒn.ə.klæst/", "người đập bỏ thần tượng/truyền thống", "The director is known as a cinematic iconoclast."), 
                ("syndication", "/ˌsɪn.dɪˈkeɪ.ʃən/", "việc cung cấp tin bài cho nhiều báo", "The comic strip went into national syndication."), 
                ("verisimilitude", "/ˌver.ɪ.sɪˈmɪl.ɪ.tjuːd/", "sự giống như thật (trong phim/văn học)", "The historical details add verisimilitude to the novel."), 
                ("ephemeral", "/ɪˈfem.ər.əl/", "sớm nở tối tàn", "Fame in the pop music industry is often ephemeral."), 
                ("voyeurism", "/vwɑːˈjɜː.rɪ.zəm/", "thói thích nhìn trộm/tò mò đời tư", "Reality TV often appeals to the audience's voyeurism.")
            ]
        }
    },
    "society_culture": {
        "title": "Xã hội & Văn hóa",
        "description": "Chính trị, tôn giáo, pháp luật và đời sống",
        "image_url": "https://images.unsplash.com/photo-1612297722143-6d0d2b9ea424?q=80&w=800&auto=format&fit=crop",
        "levels": {
            "A1": [
                ("people", "/ˈpiː.pəl/", "mọi người", "There are many people in the park."), 
                ("city", "/ˈsɪt.i/", "thành phố", "London is a very big city."), 
                ("country", "/ˈkʌn.tri/", "quốc gia", "Which country are you from?"), 
                ("law", "/lɔː/", "luật pháp", "We must obey the law."), 
                ("man", "/mæn/", "đàn ông", "That man is my uncle.")
            ],
            "A2": [
                ("culture", "/ˈkʌl.tʃər/", "văn hóa", "I love learning about Japanese culture."), 
                ("police", "/pəˈliːs/", "cảnh sát", "Call the police immediately!"), 
                ("religion", "/rɪˈlɪdʒ.ən/", "tôn giáo", "Freedom of religion is a human right."), 
                ("government", "/ˈɡʌv.ən.mənt/", "chính phủ", "The government raised taxes this year."), 
                ("society", "/səˈsaɪ.ə.ti/", "xã hội", "Technology has changed modern society.")
            ],
            "B1": [
                ("election", "/iˈlek.ʃən/", "cuộc bầu cử", "Who will win the next presidential election?"), 
                ("poverty", "/ˈpɒv.ə.ti/", "sự nghèo đói", "The charity aims to reduce child poverty."), 
                ("community", "/kəˈmjuː.nə.ti/", "cộng đồng", "The local community supported the project."), 
                ("crime", "/kraɪm/", "tội phạm", "The crime rate has dropped in our city."), 
                ("tradition", "/trəˈdɪʃ.ən/", "truyền thống", "It's a tradition to eat turkey on Thanksgiving.")
            ],
            "B2": [
                ("democracy", "/dɪˈmɒk.rə.si/", "dân chủ", "A healthy democracy requires free speech."), 
                ("discrimination", "/dɪˌskrɪm.ɪˈneɪ.ʃən/", "sự phân biệt đối xử", "The law prohibits discrimination based on gender."), 
                ("heritage", "/ˈher.ɪ.tɪdʒ/", "di sản", "We must preserve our national heritage."), 
                ("legislation", "/ˌledʒ.ɪˈsleɪ.ʃən/", "sự lập pháp", "New legislation on road safety was passed."), 
                ("prejudice", "/ˈpredʒ.ə.dɪs/", "định kiến", "Education can help to overcome racial prejudice.")
            ],
            "C1": [
                ("bureaucracy", "/bjʊəˈrɒk.rə.si/", "quan liêu", "The reform was delayed by endless bureaucracy."), 
                ("marginalize", "/ˈmɑː.dʒɪ.nəl.aɪz/", "gạt ra ngoài lề xã hội", "Poor communities often feel marginalized by politicians."), 
                ("egalitarian", "/ɪˌɡæl.ɪˈteə.ri.ən/", "bình đẳng chủ nghĩa", "They are striving to create a more egalitarian society."), 
                ("secular", "/ˈsek.jə.lər/", "thế tục (không dính líu tôn giáo)", "The constitution guarantees a secular state."), 
                ("assimilate", "/əˈsɪm.ɪ.leɪt/", "đồng hóa", "Immigrants are expected to assimilate into the culture.")
            ],
            "C2": [
                ("hegemony", "/hɪˈdʒem.ə.ni/", "quyền bá chủ", "The empire expanded to maintain its regional hegemony."), 
                ("machiavellian", "/ˌmæk.i.əˈvel.i.ən/", "xảo quyệt, thủ đoạn (chính trị)", "The dictator used machiavellian tactics to stay in power."), 
                ("demagogue", "/ˈdem.ə.ɡɒɡ/", "kẻ mị dân", "The demagogue won votes by appealing to anger and fear."), 
                ("draconian", "/drəˈkəʊ.ni.ən/", "hà khắc (luật pháp)", "The rebels protested against the draconian laws."), 
                ("parochial", "/pəˈrəʊ.ki.əl/", "thiển cận, cục bộ", "Voters are often more concerned with parochial issues.")
            ]
        }
    }
}

def seed_topic_decks():
    print("🚀 Bắt đầu tạo Siêu Kho Flashcard (10 Chủ đề x 6 Cấp độ)...")
    
    for topic_id, topic_data in TOPICS_DATA.items():
        title = topic_data["title"]
        desc = topic_data["description"]
        image_url = topic_data["image_url"]
        levels_dict = topic_data["levels"]
        
        for level, words_list in levels_dict.items():
            doc_id = f"{topic_id}_{level}"
            
            formatted_words = []
            # VÒNG LẶP ĐÃ ĐƯỢC CHỈNH SỬA ĐỂ BẮT 4 PHẦN TỬ (Thêm biến `ex`)
            for en, pho, vi, ex in words_list:
                formatted_words.append({
                    "en": en,
                    "phonetic": pho,
                    "vi": vi,
                    "example": ex  # Đưa câu ví dụ vào Firebase
                })
            
            db.collection("public_decks").document(doc_id).set({
                "id": doc_id,
                "topic_id": topic_id,
                "level": level,  
                "title": f"{title} - Cấp độ {level}", 
                "description": f"Từ vựng độ khó {level}: {desc}",
                "image_url": image_url,
                "words": formatted_words
            })
            print(f"✅ Đã tạo: {title} - Cấp độ {level} ({len(words_list)} từ)")

    print("\n🎉 HOÀN TẤT! Toàn bộ 60 Bộ từ vựng đã lên sóng.")

if __name__ == "__main__":
    seed_topic_decks()