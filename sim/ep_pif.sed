# 处理 ep_pif[0-7]
s/ep_pif\[\([0-7]\)\]/ep_pif0[\1]/g

# 处理 ep_pif[8-9]
s/ep_pif\[8\]/ep_pif1[0]/g
s/ep_pif\[9\]/ep_pif1[1]/g

# 处理 ep_pif[10-15]
s/ep_pif\[10\]/ep_pif1[2]/g
s/ep_pif\[11\]/ep_pif1[3]/g
s/ep_pif\[12\]/ep_pif1[4]/g
s/ep_pif\[13\]/ep_pif1[5]/g
s/ep_pif\[14\]/ep_pif1[6]/g
s/ep_pif\[15\]/ep_pif1[7]/g
