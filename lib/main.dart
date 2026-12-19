import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

const green = Color(0xFF126B63);
const darkGreen = Color(0xFF075B55);
const mint = Color(0xFFE5F3EE);
const pageBg = Color(0xFFF3F6F5);
const ink = Color(0xFF263632);
const muted = Color(0xFF73817D);
final money = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp', decimalDigits: 0);
String rupiah(num n) => money.format(n);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID');
  Intl.defaultLocale = 'id_ID';
  final store = ShopStore();
  await store.load();
  runApp(SiUntungApp(store: store));
}

class Product {
  Product(this.id, this.name, this.price, this.cost, this.stock, this.minimum);
  final String id;
  String name;
  int price, cost, stock, minimum;
  Map<String, dynamic> toMap() => {'id':id,'name':name,'price':price,'cost':cost,'stock':stock,'minimum':minimum};
  factory Product.fromMap(Map<String, dynamic> m) => Product(m['id'],m['name'],m['price'],m['cost'],m['stock'],m['minimum']);
}
class Sale {
  Sale(this.date,this.total,this.method,this.items);
  final DateTime date;
  final int total;
  final String method;
  final List<Map<String,dynamic>> items;
  Map<String,dynamic> toMap()=>{'date':date.toIso8601String(),'total':total,'method':method,'items':items};
  factory Sale.fromMap(Map<String,dynamic> m)=>Sale(DateTime.parse(m['date']),m['total'],m['method'],List<Map<String,dynamic>>.from((m['items'] as List).map((e)=>Map<String,dynamic>.from(e))));
}
class CashEntry {
  CashEntry(this.title,this.category,this.amount,this.date,this.income);
  final String title,category;
  final int amount;
  final DateTime date;
  final bool income;
  Map<String,dynamic> toMap()=>{'title':title,'category':category,'amount':amount,'date':date.toIso8601String(),'income':income};
  factory CashEntry.fromMap(Map<String,dynamic> m)=>CashEntry(m['title'],m['category'],m['amount'],DateTime.parse(m['date']),m['income']);
}

class ShopStore extends ChangeNotifier {
  final products=<Product>[];
  final sales=<Sale>[];
  final cash=<CashEntry>[];
  String? username, role;
  int tab=0;

  Future<void> load() async {
    final prefs=await SharedPreferences.getInstance();
    final p=prefs.getString('si_products');
    if(p==null){
      products.addAll([
        Product('1','Kopi Susu',15000,8000,40,10),
        Product('2','Roti Bakar',18000,10000,24,5),
        Product('3','Air Mineral',5000,3000,57,10),
        Product('4','Gula Aren (botol)',22000,14000,3,5),
        Product('5','Susu UHT (liter)',25000,19000,6,10),
        Product('6','Cup Plastik (pak)',16000,12000,2,4),
      ]);
      await save();
    } else {
      products.addAll((jsonDecode(p) as List).map((e)=>Product.fromMap(Map<String,dynamic>.from(e))));
    }
    final s=prefs.getString('si_sales');
    if(s!=null) sales.addAll((jsonDecode(s) as List).map((e)=>Sale.fromMap(Map<String,dynamic>.from(e))));
    final c=prefs.getString('si_cash');
    if(c!=null) cash.addAll((jsonDecode(c) as List).map((e)=>CashEntry.fromMap(Map<String,dynamic>.from(e))));
  }
  Future<void> save() async {
    final p=await SharedPreferences.getInstance();
    await p.setString('si_products',jsonEncode(products.map((e)=>e.toMap()).toList()));
    await p.setString('si_sales',jsonEncode(sales.map((e)=>e.toMap()).toList()));
    await p.setString('si_cash',jsonEncode(cash.map((e)=>e.toMap()).toList()));
  }
  bool login(String user,String pass) {
    const roles={'kasir01':'Kasir','pemilik01':'Pemilik','admin01':'Admin'};
    final key=user.trim().toLowerCase();
    if(pass!='demo1234'||!roles.containsKey(key)) return false;
    username=key; role=roles[key]; notifyListeners(); return true;
  }
  void logout(){username=null;role=null;tab=0;notifyListeners();}
  bool isToday(DateTime d){final n=DateTime.now();return d.year==n.year&&d.month==n.month&&d.day==n.day;}
  int get todaySales=>sales.where((s)=>isToday(s.date)).fold(0,(a,s)=>a+s.total);
  int get todayCount=>sales.where((s)=>isToday(s.date)).length;
  int get todayExpenses=>cash.where((e)=>!e.income&&isToday(e.date)).fold(0,(a,e)=>a+e.amount);
  int get revenue=>sales.fold(0,(a,s)=>a+s.total);
  int get cogs=>sales.fold(0,(a,s)=>a+s.items.fold<int>(0,(b,i)=>b+(i['cost'] as int)*(i['qty'] as int)));
  int get expenses=>cash.where((e)=>!e.income&&e.category!='Pembelian stok').fold(0,(a,e)=>a+e.amount);
  int get gross=>revenue-cogs;
  int get net=>gross-expenses;
  int get balance=>revenue+cash.fold(0,(a,e)=>a+(e.income?e.amount:-e.amount));
  List<Product> get lowStock=>products.where((p)=>p.stock<=p.minimum).toList();

  Future<bool> checkout(Map<String,int> cart,String method,int paid) async {
    if(cart.isEmpty) return false;
    var total=0;
    final lines=<Map<String,dynamic>>[];
    for(final entry in cart.entries){
      final p=products.firstWhere((p)=>p.id==entry.key);
      if(entry.value<1||p.stock<entry.value) return false;
      total+=p.price*entry.value;
      lines.add({'name':p.name,'price':p.price,'cost':p.cost,'qty':entry.value});
    }
    if(method=='Tunai'&&paid<total) return false;
    for(final entry in cart.entries){products.firstWhere((p)=>p.id==entry.key).stock-=entry.value;}
    sales.insert(0,Sale(DateTime.now(),total,method,lines));
    await save(); notifyListeners(); return true;
  }
  Future<void> addProduct(String name,int price,int cost,int stock,int min) async {
    products.add(Product(DateTime.now().microsecondsSinceEpoch.toString(),name,price,cost,stock,min));
    await save(); notifyListeners();
  }
  Future<void> stockIn(Product p,int qty) async {
    p.stock+=qty;
    cash.insert(0,CashEntry('Pembelian stok: '+p.name,'Pembelian stok',p.cost*qty,DateTime.now(),false));
    await save(); notifyListeners();
  }
  Future<void> deleteProduct(Product p) async {products.removeWhere((e)=>e.id==p.id);await save();notifyListeners();}
  Future<void> addCash(String title,String category,int amount,bool income) async {
    cash.insert(0,CashEntry(title,category,amount,DateTime.now(),income));
    await save();notifyListeners();
  }
}

class SiUntungApp extends StatelessWidget {
  const SiUntungApp({super.key,required this.store});
  final ShopStore store;
  @override
  Widget build(BuildContext context)=>AnimatedBuilder(
    animation:store,
    builder:(context,_)=>MaterialApp(
      title:'SiUntung',
      debugShowCheckedModeBanner:false,
      theme:ThemeData(
        useMaterial3:true,
        colorScheme:ColorScheme.fromSeed(seedColor:green,primary:green),
        scaffoldBackgroundColor:pageBg,
        inputDecorationTheme:InputDecorationTheme(
          filled:true,fillColor:Colors.white,
          border:OutlineInputBorder(borderRadius:BorderRadius.circular(13)),
        ),
      ),
      home:store.username==null?LoginPage(store:store):MainPage(store:store),
    ),
  );
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key,required this.store});
  final ShopStore store;
  @override State<LoginPage> createState()=>_LoginPageState();
}
class _LoginPageState extends State<LoginPage>{
  final user=TextEditingController(text:'kasir01');
  final pass=TextEditingController(text:'demo1234');
  bool hide=true;
  @override void dispose(){user.dispose();pass.dispose();super.dispose();}
  void signIn(){
    if(!widget.store.login(user.text,pass.text)){
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Akun atau kata sandi demo salah.')));
    }
  }
  @override
  Widget build(BuildContext context)=>Scaffold(
    body:Container(
      decoration:const BoxDecoration(
        gradient:LinearGradient(begin:Alignment.topLeft,end:Alignment.bottomRight,colors:[darkGreen,Color(0xFF178478),Color(0xFFEFF4F2)],stops:[0,.43,.43]),
      ),
      child:SafeArea(
        child:Center(
          child:SingleChildScrollView(
            padding:const EdgeInsets.all(20),
            child:ConstrainedBox(
              constraints:const BoxConstraints(maxWidth:440),
              child:Column(children:[
                const SizedBox(height:24),
                Container(width:86,height:86,decoration:const BoxDecoration(color:mint,shape:BoxShape.circle),child:const Center(child:Text('SU',style:TextStyle(color:darkGreen,fontSize:34,fontWeight:FontWeight.w900)))),
                const SizedBox(height:10),
                const Text('SiUntung.',style:TextStyle(color:Colors.white,fontSize:36,fontWeight:FontWeight.w900)),
                const Text('Kasir & manajemen usaha',style:TextStyle(color:Colors.white70)),
                const SizedBox(height:28),
                Card(
                  child:Padding(
                    padding:const EdgeInsets.all(23),
                    child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                      const Text('●  SELAMAT DATANG',style:TextStyle(color:green,fontWeight:FontWeight.w900,letterSpacing:1)),
                      const SizedBox(height:18),
                      const Text('Masuk ke akun usaha',style:TextStyle(fontSize:24,fontWeight:FontWeight.w900,color:ink)),
                      const SizedBox(height:8),
                      const Text('Kelola transaksi dan pantau usahamu dalam satu aplikasi.',style:TextStyle(color:muted)),
                      const SizedBox(height:20),
                      const Text('Nama pengguna',style:TextStyle(fontWeight:FontWeight.w700)),
                      TextField(controller:user,decoration:const InputDecoration(prefixIcon:Icon(Icons.person_outline))),
                      const SizedBox(height:14),
                      const Text('Kata sandi',style:TextStyle(fontWeight:FontWeight.w700)),
                      TextField(controller:pass,obscureText:hide,decoration:InputDecoration(prefixIcon:const Icon(Icons.lock_outline),suffixIcon:IconButton(onPressed:()=>setState(()=>hide=!hide),icon:Icon(hide?Icons.visibility_outlined:Icons.visibility_off_outlined))),onSubmitted:(_)=>signIn()),
                      const SizedBox(height:20),
                      SizedBox(width:double.infinity,height:50,child:FilledButton(onPressed:signIn,child:const Text('MASUK  →',style:TextStyle(fontWeight:FontWeight.w900)))),
                      const SizedBox(height:14),
                      const Center(child:Text('Demo: kasir01 / pemilik01 / admin01',style:TextStyle(color:muted,fontSize:12))),
                      const Center(child:Text('Kata sandi: demo1234',style:TextStyle(color:muted,fontSize:12))),
                    ]),
                  ),
                ),
                const SizedBox(height:12),
                const Text('Mode demo • Data tersimpan di perangkat ini',style:TextStyle(color:Colors.white,fontSize:12)),
              ]),
            ),
          ),
        ),
      ),
    ),
  );
}

class MainPage extends StatelessWidget {
  const MainPage({super.key,required this.store});
  final ShopStore store;
  static const labels=['Beranda','Kasir','Stok','Kas','Laporan'];
  static const icons=[Icons.home_outlined,Icons.shopping_cart_outlined,Icons.inventory_2_outlined,Icons.account_balance_wallet_outlined,Icons.analytics_outlined];
  @override
  Widget build(BuildContext context){
    final pages=[Dashboard(store:store),Cashier(store:store),Stock(store:store),Cash(store:store),Report(store:store)];
    final allowed = store.role=='Kasir' ? [0,1] : store.role=='Admin' ? [0,2,3,4] : [0,1,2,3,4];
    if (!allowed.contains(store.tab)) store.tab=allowed.first;
    return Scaffold(
      body:IndexedStack(index:store.tab,children:pages),
      bottomNavigationBar:NavigationBar(
        selectedIndex:allowed.indexOf(store.tab),
        onDestinationSelected:(i){store.tab=allowed[i];store.notifyListeners();},
        destinations:allowed.map((i)=>NavigationDestination(icon:Icon(icons[i]),label:labels[i])).toList(),
      ),
    );
  }
}

class Header extends StatelessWidget {
  const Header(this.title,this.subtitle,{super.key});
  final String title,subtitle;
  @override
  Widget build(BuildContext context)=>Container(
    decoration:const BoxDecoration(gradient:LinearGradient(colors:[darkGreen,Color(0xFF238879)]),borderRadius:BorderRadius.vertical(bottom:Radius.circular(18))),
    padding:const EdgeInsets.fromLTRB(20,17,16,17),
    child:SafeArea(bottom:false,child:Row(children:[
      Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(title,style:const TextStyle(color:Colors.white,fontSize:25,fontWeight:FontWeight.w900)),
        Text(subtitle,style:const TextStyle(color:Colors.white70,fontSize:13)),
      ])),
      const Icon(Icons.notifications_none,color:Colors.white),
    ])),
  );
}
class Metric extends StatelessWidget {
  const Metric(this.label,this.value,this.icon,this.tint,{super.key});
  final String label,value; final IconData icon; final Color tint;
  @override
  Widget build(BuildContext context)=>Card(
    child:Padding(padding:const EdgeInsets.all(13),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Container(width:34,height:34,decoration:BoxDecoration(color:tint,borderRadius:BorderRadius.circular(10)),child:Icon(icon,color:green)),
      const Spacer(),
      Text(label,style:const TextStyle(color:muted,fontSize:12)),
      FittedBox(fit:BoxFit.scaleDown,child:Text(value,style:const TextStyle(fontSize:18,fontWeight:FontWeight.w900,color:ink))),
    ])),
  );
}
class Dashboard extends StatelessWidget {
  const Dashboard({super.key,required this.store});
  final ShopStore store;
  @override
  Widget build(BuildContext context)=>ListView(children:[
    const Header('Beranda','SiUntung • Ringkasan usaha'),
    Padding(padding:const EdgeInsets.all(15),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('Ringkasan usaha',style:TextStyle(fontSize:19,fontWeight:FontWeight.w900)),
      Text(DateFormat('dd MMMM yyyy','id_ID').format(DateTime.now()),style:const TextStyle(color:muted)),
      const SizedBox(height:12),
      GridView.count(shrinkWrap:true,physics:const NeverScrollableScrollPhysics(),crossAxisCount:2,crossAxisSpacing:10,mainAxisSpacing:10,childAspectRatio:1.48,children:[
        Metric('Omzet hari ini',rupiah(store.todaySales),Icons.trending_up,mint),
        Metric('Transaksi',store.todayCount.toString(),Icons.receipt_long,const Color(0xFFEAF1FA)),
        Metric('Pengeluaran',rupiah(store.todayExpenses),Icons.south_east,const Color(0xFFFFEEE5)),
        Metric('Saldo kas',rupiah(store.balance),Icons.account_balance_wallet_outlined,mint),
      ]),
      const SizedBox(height:14),
      Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Text('Aktivitas terbaru',style:TextStyle(fontWeight:FontWeight.w900,fontSize:17)),
        const SizedBox(height:8),
        if(store.sales.isEmpty) const Text('Belum ada transaksi. Mulai transaksi pertama melalui menu Kasir.',style:TextStyle(color:muted))
        else ...store.sales.take(4).map((s)=>ListTile(contentPadding:EdgeInsets.zero,leading:const CircleAvatar(backgroundColor:mint,child:Icon(Icons.receipt_long,color:green)),title:Text(rupiah(s.total),style:const TextStyle(fontWeight:FontWeight.w800)),subtitle:Text(DateFormat('dd/MM/yyyy HH:mm').format(s.date)+' • '+s.method))),
      ]))),
      if(store.lowStock.isNotEmpty) Card(color:const Color(0xFFFFF3D6),child:ListTile(leading:const Icon(Icons.warning_amber_rounded,color:Color(0xFF916C1B)),title:Text(store.lowStock.length.toString()+' produk hampir habis',style:const TextStyle(fontWeight:FontWeight.w900)),subtitle:const Text('Periksa stok minimum produk.'))),
      const SizedBox(height:10),
      if(store.role!='Admin') SizedBox(width:double.infinity,height:50,child:FilledButton.icon(onPressed:(){store.tab=1;store.notifyListeners();},icon:const Icon(Icons.add),label:const Text('Transaksi Baru'))),
    ])),
  ]);
}

class Cashier extends StatefulWidget {
  const Cashier({super.key,required this.store});
  final ShopStore store;
  @override State<Cashier> createState()=>_CashierState();
}
class _CashierState extends State<Cashier> {
  final cart=<String,int>{};
  final paid=TextEditingController();
  String method='Tunai';
  int get total=>widget.store.products.fold(0,(a,p)=>a+p.price*(cart[p.id]??0));
  int get received=>int.tryParse(paid.text.replaceAll(RegExp(r'[^0-9]'),''))??0;
  @override void dispose(){paid.dispose();super.dispose();}
  @override
  Widget build(BuildContext context)=>ListView(children:[
    const Header('Kasir','Catat penjualan dengan mudah'),
    Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('Pilih produk',style:TextStyle(fontSize:18,fontWeight:FontWeight.w900)),
      ...widget.store.products.map((p)=>Card(child:ListTile(
        leading:const CircleAvatar(backgroundColor:mint,child:Icon(Icons.inventory_2_outlined,color:green)),
        title:Text(p.name,style:const TextStyle(fontWeight:FontWeight.w800)),
        subtitle:Text(rupiah(p.price)+' • Stok '+p.stock.toString(),style:const TextStyle(color:muted)),
        trailing:Row(mainAxisSize:MainAxisSize.min,children:[
          if((cart[p.id]??0)>0) Text(cart[p.id].toString()+'  '),
          IconButton(onPressed:p.stock>(cart[p.id]??0)?()=>setState(()=>cart[p.id]=(cart[p.id]??0)+1):null,icon:const Icon(Icons.add_circle,color:green)),
        ]),
      ))),
      Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Row(children:[const Expanded(child:Text('Total',style:TextStyle(fontSize:18,fontWeight:FontWeight.w900))),Text(rupiah(total),style:const TextStyle(color:green,fontSize:21,fontWeight:FontWeight.w900))]),
        const Divider(height:24),
        const Text('Metode pembayaran',style:TextStyle(fontWeight:FontWeight.w800)),
        Wrap(spacing:6,children:['Tunai','QRIS','Transfer'].map((v)=>ChoiceChip(label:Text(v),selected:method==v,onSelected:(_)=>setState(()=>method=v))).toList()),
        if(method=='Tunai') ...[
          const SizedBox(height:10),const Text('Uang diterima'),
          TextField(controller:paid,keyboardType:TextInputType.number,onChanged:(_)=>setState((){}),decoration:const InputDecoration(prefixText:'Rp  ',hintText:'0')),
          Row(children:[const Expanded(child:Text('Uang kembalian',style:TextStyle(color:muted))),Text(rupiah(received>=total?received-total:0),style:const TextStyle(color:green,fontWeight:FontWeight.w900))]),
        ],
        const SizedBox(height:12),
        SizedBox(width:double.infinity,height:48,child:FilledButton(onPressed:total==0?null:_pay,child:const Text('BAYAR & SIMPAN STRUK'))),
      ]))),
    ])),
  ]);
  Future<void> _pay() async {
    final totalPaid=total;
    final ok=await widget.store.checkout(cart,method,received);
    if(!ok){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Periksa stok dan jumlah uang diterima.')));return;}
    final change=method=='Tunai'?received-totalPaid:0;
    setState((){cart.clear();paid.clear();});
    if(!mounted)return;
    showDialog(context:context,builder:(_)=>AlertDialog(title:const Text('Transaksi berhasil'),content:Text('Total: '+rupiah(totalPaid)+'\nPembayaran: '+method+'\nKembalian: '+rupiah(change)),actions:[TextButton(onPressed:()=>Navigator.pop(context),child:const Text('Selesai'))]));
  }
}

class Stock extends StatelessWidget {
  const Stock({super.key,required this.store});
  final ShopStore store;
  @override
  Widget build(BuildContext context)=>ListView(children:[
    const Header('Produk & Stok','Pantau persediaan usahamu'),
    Padding(padding:const EdgeInsets.all(14),child:Column(children:[
      ...store.products.map((p)=>Card(child:ListTile(
        leading:const CircleAvatar(backgroundColor:mint,child:Icon(Icons.inventory_2_outlined,color:green)),
        title:Text(p.name,style:const TextStyle(fontWeight:FontWeight.w900)),
        subtitle:Text('Jual '+rupiah(p.price)+' · Modal '+rupiah(p.cost)+'\nMinimum '+p.minimum.toString(),style:const TextStyle(color:muted)),
        isThreeLine:true,
        trailing:Column(mainAxisAlignment:MainAxisAlignment.center,children:[
          Text(p.stock.toString(),style:TextStyle(fontWeight:FontWeight.w900,color:p.stock<=p.minimum?Colors.red:green)),
          TextButton(onPressed:()=>_stockIn(context,p),child:const Text('+ Stok')),
        ]),
        onLongPress:()=>_delete(context,p),
      ))),
      SizedBox(width:double.infinity,height:48,child:FilledButton.icon(onPressed:()=>_add(context),icon:const Icon(Icons.add),label:const Text('Tambah Produk'))),
      const Text('Tekan dan tahan produk untuk menghapusnya.',style:TextStyle(color:muted,fontSize:11)),
    ])),
  ]);
  Future<void> _add(BuildContext context) async {
    final n=TextEditingController(),p=TextEditingController(),c=TextEditingController(),s=TextEditingController(text:'0'),m=TextEditingController(text:'5');
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Tambah produk'),
      content:SingleChildScrollView(child:Column(children:[
        TextField(controller:n,decoration:const InputDecoration(labelText:'Nama produk')),
        TextField(controller:p,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Harga jual')),
        TextField(controller:c,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Harga modal')),
        TextField(controller:s,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Stok awal')),
        TextField(controller:m,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Stok minimum')),
      ])),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Batal')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Simpan'))],
    ));
    if(ok==true&&n.text.trim().isNotEmpty) await store.addProduct(n.text.trim(),int.tryParse(p.text)??0,int.tryParse(c.text)??0,int.tryParse(s.text)??0,int.tryParse(m.text)??0);
  }
  Future<void> _stockIn(BuildContext context,Product p) async {
    final q=TextEditingController();
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text('Stok masuk • '+p.name),content:TextField(controller:q,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Jumlah masuk')),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Batal')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Simpan'))]));
    final qty=int.tryParse(q.text)??0;
    if(ok==true&&qty>0)await store.stockIn(p,qty);
  }
  Future<void> _delete(BuildContext context,Product p) async {
    final ok=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:const Text('Hapus produk?'),content:Text(p.name),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Batal')),TextButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Hapus'))]));
    if(ok==true)await store.deleteProduct(p);
  }
}

class Cash extends StatefulWidget {
  const Cash({super.key,required this.store});
  final ShopStore store;
  @override State<Cash> createState()=>_CashState();
}
class _CashState extends State<Cash> {
  final title=TextEditingController(),amount=TextEditingController();
  bool income=false;
  String category='Bahan baku';
  final categories=['Bahan baku','Listrik, air, lainnya','Sewa','Gaji','Transportasi','Lainnya'];
  @override void dispose(){title.dispose();amount.dispose();super.dispose();}
  @override
  Widget build(BuildContext context)=>ListView(children:[
    const Header('Kas & Pengeluaran','Pantau arus uang masuk dan keluar'),
    Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Card(child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        const Text('Catat transaksi',style:TextStyle(fontWeight:FontWeight.w900,fontSize:18)),
        DropdownButtonFormField<bool>(value:income,items:const[DropdownMenuItem(value:false,child:Text('Pengeluaran')),DropdownMenuItem(value:true,child:Text('Kas masuk'))],onChanged:(v)=>setState(()=>income=v??false)),
        const SizedBox(height:8),
        DropdownButtonFormField<String>(value:category,items:categories.map((v)=>DropdownMenuItem(value:v,child:Text(v))).toList(),onChanged:(v)=>setState(()=>category=v??categories.first)),
        TextField(controller:title,decoration:const InputDecoration(labelText:'Catatan',hintText:'Contoh: beli susu 10 liter')),
        TextField(controller:amount,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Nominal',prefixText:'Rp  ')),
        const SizedBox(height:10),
        SizedBox(width:double.infinity,height:48,child:FilledButton(onPressed:_save,child:const Text('SIMPAN'))),
      ]))),
      const Text('Catatan terbaru',style:TextStyle(fontWeight:FontWeight.w900,fontSize:18)),
      ...widget.store.cash.take(30).map((e)=>Card(child:ListTile(
        leading:Icon(e.income?Icons.trending_up:Icons.trending_down,color:e.income?green:Colors.red),
        title:Text(e.title,style:const TextStyle(fontWeight:FontWeight.w800)),
        subtitle:Text(e.category+' • '+DateFormat('dd/MM/yyyy').format(e.date)),
        trailing:Text((e.income?'+':'−')+rupiah(e.amount),style:TextStyle(color:e.income?green:Colors.red,fontWeight:FontWeight.w900)),
      ))),
    ])),
  ]);
  Future<void> _save() async {
    final v=int.tryParse(amount.text.replaceAll(RegExp(r'[^0-9]'),''))??0;
    if(title.text.trim().isEmpty||v<=0){ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Isi catatan dan nominal dengan benar.')));return;}
    await widget.store.addCash(title.text.trim(),category,v,income);
    title.clear();amount.clear();
    if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Catatan tersimpan.')));
  }
}

class Report extends StatelessWidget {
  const Report({super.key,required this.store});
  final ShopStore store;
  Widget line(String label,String value,{bool strong=false})=>Padding(padding:const EdgeInsets.all(13),child:Row(children:[
    Expanded(child:Text(label,style:TextStyle(color:strong?green:ink,fontWeight:strong?FontWeight.w900:FontWeight.w500))),
    Text(value,style:TextStyle(color:strong?green:ink,fontWeight:FontWeight.w900)),
  ]));
  @override
  Widget build(BuildContext context)=>ListView(children:[
    const Header('Laporan','Ringkasan keuangan usahamu'),
    Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      const Text('Laporan laba rugi',style:TextStyle(fontWeight:FontWeight.w900,fontSize:18)),
      const Text('Nilai dalam rupiah',style:TextStyle(color:muted)),
      Card(child:Column(children:[
        line('Pendapatan penjualan',rupiah(store.revenue)),
        line('Harga pokok penjualan','('+rupiah(store.cogs)+')'),
        Container(color:mint,child:line('Laba kotor',rupiah(store.gross),strong:true)),
        line('Pengeluaran operasional','('+rupiah(store.expenses)+')'),
        Container(color:green,child:DefaultTextStyle(style:const TextStyle(color:Colors.white),child:line('Laba bersih',rupiah(store.net),strong:true))),
      ])),
      const SizedBox(height:10),
      Card(child:Column(children:[
        line('Jumlah transaksi',store.sales.length.toString()),
        line('Produk terdaftar',store.products.length.toString()),
        line('Saldo kas',rupiah(store.balance)),
      ])),
      const SizedBox(height:10),
      SizedBox(width:double.infinity,height:48,child:OutlinedButton.icon(onPressed:()=>_copyCsv(context),icon:const Icon(Icons.copy),label:const Text('Salin laporan CSV untuk Excel'))),
      const Text('CSV dapat ditempel ke Excel atau Google Sheets. Ekspor PDF/XLSX merupakan pekerjaan tahap berikutnya.',style:TextStyle(color:muted,fontSize:11)),
    ])),
  ]);
  Future<void> _copyCsv(BuildContext context) async {
    final csv='Keterangan,Nilai\n'
      +'Pendapatan penjualan,'+store.revenue.toString()+'\n'
      +'Harga pokok penjualan,'+store.cogs.toString()+'\n'
      +'Laba kotor,'+store.gross.toString()+'\n'
      +'Pengeluaran operasional,'+store.expenses.toString()+'\n'
      +'Laba bersih,'+store.net.toString()+'\n'
      +'Saldo kas,'+store.balance.toString()+'\n\nTanggal,Total,Metode\n'
      +store.sales.map((s)=>DateFormat('yyyy-MM-dd HH:mm').format(s.date)+','+s.total.toString()+','+s.method).join('\n');
    await Clipboard.setData(ClipboardData(text:csv));
    if(context.mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Data CSV disalin. Tempel ke Excel.')));
  }
}
